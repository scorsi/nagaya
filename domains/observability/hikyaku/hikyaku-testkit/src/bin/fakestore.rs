//! Test-only refusing proxy in front of a real store (the `rejected` system test, ADR 0005).
//!
//! `fakestore LISTEN_PORT UPSTREAM_PORT CERT KEY CA STATE_DIR`
//!
//! Serves HTTPS on LISTEN_PORT with CERT and KEY, and forwards every request unchanged to
//! https://127.0.0.1:UPSTREAM_PORT (verified against CA), relaying the answer, except as
//! `STATE_DIR/mode` says (read at each push, absent = pass):
//!
//! - pass: forward everything;
//! - refuse-once: answer 400 PushRejected{record_index, "test-refused"} for the first record
//!   holding the marker `refuse-me`, then switch to pass;
//! - refuse-once-then-down: the same, then switch to down;
//! - refuse-replacements: refuse a record holding the marker, and any replacement (a nisshi
//!   `rejected` record or a masu `rejected:` scrape), every time;
//! - down: answer 503 to every push.
//!
//! Every push is logged to `STATE_DIR/requests.ndjson` (t, first_seq, records, code) and every
//! refusal to `STATE_DIR/refused.ndjson` (t, seq, the refused bytes in base64), the test's
//! oracle. The real stores never refuse a record hikyaku builds (same rules, ADR 0003), so a
//! disagreement can only be staged; this proxy stages it while the real store still validates
//! and stores the replacement.

use rustls::pki_types::pem::PemObject;
use rustls::pki_types::{CertificateDer, PrivateKeyDer};
use std::io::{BufRead, BufReader, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

const MARKER: &[u8] = b"refuse-me";

struct Proxy {
    upstream: String,
    agent: ureq::Agent,
    state: PathBuf,
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [listen, upstream, cert, key, ca, state] = args.as_slice() else {
        eprintln!("usage: fakestore LISTEN_PORT UPSTREAM_PORT CERT KEY CA STATE_DIR");
        std::process::exit(2);
    };
    std::fs::create_dir_all(state).expect("state dir");
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let chain = CertificateDer::pem_file_iter(cert)
        .and_then(|c| c.collect::<Result<Vec<_>, _>>())
        .expect("cert");
    let server = rustls::ServerConfig::builder_with_provider(provider.clone())
        .with_safe_default_protocol_versions()
        .expect("protocols")
        .with_no_client_auth()
        .with_single_cert(chain, PrivateKeyDer::from_pem_file(key).expect("key"))
        .expect("server config");
    let mut roots = rustls::RootCertStore::empty();
    for c in CertificateDer::pem_file_iter(ca).expect("ca") {
        roots.add(c.expect("ca")).expect("ca");
    }
    let client = rustls::ClientConfig::builder_with_provider(provider)
        .with_safe_default_protocol_versions()
        .expect("protocols")
        .with_root_certificates(roots)
        .with_no_client_auth();
    let proxy = Arc::new(Proxy {
        upstream: format!("https://127.0.0.1:{upstream}"),
        agent: ureq::AgentBuilder::new()
            .tls_config(Arc::new(client))
            .redirects(0)
            .build(),
        state: PathBuf::from(state),
    });
    let server = Arc::new(server);
    for conn in TcpListener::bind(format!("0.0.0.0:{listen}"))
        .expect("listen")
        .incoming()
    {
        let Ok(conn) = conn else { continue };
        let (proxy, server) = (proxy.clone(), server.clone());
        std::thread::spawn(move || {
            let tls =
                rustls::StreamOwned::new(rustls::ServerConnection::new(server).unwrap(), conn);
            // A connection ends at the client's close or the first malformed request.
            let _ = serve(&proxy, tls);
        });
    }
}

type Tls = rustls::StreamOwned<rustls::ServerConnection, TcpStream>;

/// One HTTP/1.1 request after another on a kept-alive connection.
fn serve(proxy: &Proxy, tls: Tls) -> std::io::Result<()> {
    let mut reader = BufReader::new(tls);
    loop {
        let mut line = String::new();
        if reader.read_line(&mut line)? == 0 {
            return Ok(());
        }
        let mut parts = line.split_whitespace();
        let (method, path) = (
            parts.next().unwrap_or("").to_string(),
            parts.next().unwrap_or("").to_string(),
        );
        let mut headers = Vec::new();
        loop {
            let mut h = String::new();
            reader.read_line(&mut h)?;
            let h = h.trim_end();
            if h.is_empty() {
                break;
            }
            if let Some((k, v)) = h.split_once(':') {
                headers.push((k.trim().to_string(), v.trim().to_string()));
            }
        }
        let length = header(&headers, "content-length")
            .and_then(|v| v.parse().ok())
            .unwrap_or(0);
        let mut body = vec![0; length];
        reader.read_exact(&mut body)?;
        let (code, out_headers, out) = if method == "POST" {
            proxy.push(&path, &headers, &body)
        } else {
            proxy.forward(&method, &path, &headers, None)
        };
        let stream = reader.get_mut();
        write!(stream, "HTTP/1.1 {code} {}\r\n", reason(code))?;
        for (k, v) in &out_headers {
            write!(stream, "{k}: {v}\r\n")?;
        }
        write!(stream, "Content-Length: {}\r\n\r\n", out.len())?;
        stream.write_all(&out)?;
        stream.flush()?;
    }
}

fn header<'a>(headers: &'a [(String, String)], name: &str) -> Option<&'a str> {
    headers
        .iter()
        .find(|(k, _)| k.eq_ignore_ascii_case(name))
        .map(|(_, v)| v.as_str())
}

fn reason(code: u16) -> &'static str {
    match code {
        200 => "OK",
        400 => "Bad Request",
        503 => "Service Unavailable",
        _ => "",
    }
}

type Answer = (u16, Vec<(String, String)>, Vec<u8>);

impl Proxy {
    fn forward(
        &self,
        method: &str,
        path: &str,
        headers: &[(String, String)],
        body: Option<&[u8]>,
    ) -> Answer {
        let mut req = self
            .agent
            .request(method, &format!("{}{path}", self.upstream));
        for (k, v) in headers {
            if !["host", "connection", "content-length"]
                .iter()
                .any(|h| k.eq_ignore_ascii_case(h))
            {
                req = req.set(k, v);
            }
        }
        let sent = match body {
            Some(b) => req.send_bytes(b),
            None => req.call(),
        };
        let resp = match sent {
            Ok(r) | Err(ureq::Error::Status(_, r)) => r,
            Err(e) => return (502, vec![], e.to_string().into_bytes()),
        };
        let code = resp.status();
        let keep = ["content-type", "www-authenticate"]
            .iter()
            .filter_map(|h| resp.header(h).map(|v| (h.to_string(), v.to_string())))
            .collect();
        let mut data = Vec::new();
        let _ = resp.into_reader().read_to_end(&mut data);
        (code, keep, data)
    }

    fn push(&self, path: &str, headers: &[(String, String)], body: &[u8]) -> Answer {
        let mode = std::fs::read_to_string(self.state.join("mode"))
            .map(|m| m.trim().to_string())
            .unwrap_or_else(|_| "pass".to_string());
        // A malformed body is the store's to answer.
        let (first_seq, records) = zstd::decode_all(body)
            .ok()
            .and_then(|pb| push_request(&pb))
            .unwrap_or((0, vec![]));
        let refusing = [
            "refuse-once",
            "refuse-once-then-down",
            "refuse-replacements",
        ]
        .contains(&mode.as_str());
        let refuse = records.iter().position(|r| {
            refusing
                && (contains(r, MARKER) || (mode == "refuse-replacements" && is_replacement(r)))
        });
        let answer = if mode == "down" {
            (503, vec![], vec![])
        } else if let Some(i) = refuse {
            let entry = serde_json::json!({"t": now(), "seq": first_seq + i as u64, "b64": base64(&records[i])});
            log(&self.state, "refused.ndjson", &entry);
            let follow = match mode.as_str() {
                "refuse-once" => Some("pass"),
                "refuse-once-then-down" => Some("down"),
                _ => None,
            };
            if let Some(f) = follow {
                std::fs::write(self.state.join("mode"), format!("{f}\n")).expect("mode");
            }
            let ct = vec![(
                "Content-Type".to_string(),
                "application/x-protobuf".to_string(),
            )];
            (400, ct, rejected(i as u64))
        } else {
            self.forward("POST", path, headers, Some(body))
        };
        let entry = serde_json::json!({"t": now(), "first_seq": first_seq, "records": records.len(), "code": answer.0});
        log(&self.state, "requests.ndjson", &entry);
        answer
    }
}

fn contains(haystack: &[u8], needle: &[u8]) -> bool {
    haystack.windows(needle.len()).any(|w| w == needle)
}

fn is_replacement(record: &[u8]) -> bool {
    contains(record, br#""event":"rejected""#) || contains(record, br#""error":"rejected:"#)
}

fn now() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs_f64()
}

fn log(state: &Path, name: &str, entry: &serde_json::Value) {
    let mut f = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(state.join(name))
        .expect(name);
    writeln!(f, "{entry}").expect(name);
}

fn varint(buf: &[u8], i: &mut usize) -> Option<u64> {
    let (mut n, mut shift) = (0u64, 0);
    loop {
        let b = *buf.get(*i)?;
        *i += 1;
        n |= u64::from(b & 0x7f) << shift;
        shift += 7;
        if b < 0x80 {
            return Some(n);
        }
    }
}

fn encode_varint(mut n: u64, out: &mut Vec<u8>) {
    loop {
        let b = (n & 0x7f) as u8;
        n >>= 7;
        out.push(if n > 0 { b | 0x80 } else { b });
        if n == 0 {
            return;
        }
    }
}

/// first_seq (field 3) and records (field 4) of a PushRequest, both stores' shape.
fn push_request(pb: &[u8]) -> Option<(u64, Vec<Vec<u8>>)> {
    let (mut first_seq, mut records, mut i) = (0, Vec::new(), 0);
    while i < pb.len() {
        let key = varint(pb, &mut i)?;
        match key & 7 {
            0 => {
                let v = varint(pb, &mut i)?;
                if key >> 3 == 3 {
                    first_seq = v;
                }
            }
            2 => {
                let len = varint(pb, &mut i)? as usize;
                let field = pb.get(i..i + len)?;
                if key >> 3 == 4 {
                    records.push(field.to_vec());
                }
                i += len;
            }
            _ => return None,
        }
    }
    Some((first_seq, records))
}

/// PushRejected{record_index = index, reason = "test-refused"}.
fn rejected(index: u64) -> Vec<u8> {
    let reason = b"test-refused";
    let mut out = vec![0x08];
    encode_varint(index, &mut out);
    out.push(0x12);
    encode_varint(reason.len() as u64, &mut out);
    out.extend_from_slice(reason);
    out
}

/// Standard base64 with padding (RFC 4648 section 4).
fn base64(data: &[u8]) -> String {
    const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::new();
    for chunk in data.chunks(3) {
        let n = chunk
            .iter()
            .enumerate()
            .fold(0u32, |n, (i, b)| n | u32::from(*b) << (16 - 8 * i));
        for i in 0..4 {
            out.push(if i <= chunk.len() {
                ALPHABET[(n >> (18 - 6 * i) & 63) as usize] as char
            } else {
                '='
            });
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn push_request_round_trip() {
        // first_seq = 300 (field 3, varint), two records (field 4), an ignored field 1.
        let pb = [
            &[0x0a, 1, b'n'][..],
            &[0x18, 0xac, 0x02],
            &[0x22, 2, b'a', b'b'],
            &[0x22, 1, b'c'],
        ]
        .concat();
        assert_eq!(
            push_request(&pb),
            Some((300, vec![b"ab".to_vec(), b"c".to_vec()]))
        );
        assert_eq!(push_request(&[0x0b]), None); // wire type 3: refused
        assert_eq!(
            rejected(300),
            [&[0x08, 0xac, 0x02, 0x12, 12][..], b"test-refused"].concat()
        );
    }

    #[test]
    fn base64_rfc4648() {
        for (raw, enc) in [
            ("", ""),
            ("f", "Zg=="),
            ("fo", "Zm8="),
            ("foo", "Zm9v"),
            ("foobar", "Zm9vYmFy"),
        ] {
            assert_eq!(base64(raw.as_bytes()), enc);
        }
    }
}
