//! Sends one handshake_init (spec §5.1, §5.5, §7.1 to §7.4) carrying an arbitrary certificate
//! TLV, then waits for any reply. A kekkai node refuses to send a certificate that does not
//! bind its own key (spec §4.2), so the certificates system test forges that message here
//! (ADR 0035).
//!
//! Usage: forge-init PRIVATE_KEY RESPONDER_KEY CERTIFICATE HOST PORT (keys and certificate in
//! base64). Prints "reply" and exits 0 when anything came back within 3 s, "silence" and 1
//! otherwise.

use std::net::UdpSocket;
use std::process::ExitCode;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use base64::Engine;
use base64::engine::general_purpose::STANDARD;
use kekkai_core::handshake::Initiator;
use kekkai_core::keys::{StaticKey, public_key_from_text};
use kekkai_core::tai64n::Tai64n;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [private, responder, certificate, host, port] = args.as_slice() else {
        eprintln!("usage: forge-init PRIVATE_KEY RESPONDER_KEY CERTIFICATE HOST PORT");
        return ExitCode::from(2);
    };
    let local = StaticKey::from_text(private).expect("PRIVATE_KEY: base64 of 32 bytes");
    let remote = public_key_from_text(responder).expect("RESPONDER_KEY: base64 of 32 bytes");
    let certificate = STANDARD.decode(certificate).expect("CERTIFICATE: base64");
    let port: u16 = port.parse().expect("PORT: a UDP port");

    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("a clock past 1970");
    let timestamp = Tai64n::from_unix(now.as_secs(), now.subsec_nanos());
    // Any sender index: one message, whose reply is never processed.
    let (_, datagram) = Initiator::with_certificate(
        &local,
        &remote,
        now.subsec_nanos(),
        timestamp,
        Some(&certificate),
    );

    let socket = UdpSocket::bind("0.0.0.0:0").expect("a UDP socket");
    socket
        .set_read_timeout(Some(Duration::from_secs(3)))
        .expect("a read timeout");
    socket
        .send_to(&datagram, (host.as_str(), port))
        .expect("the datagram sent");
    let mut reply = [0u8; 2048];
    if socket.recv_from(&mut reply).is_ok() {
        println!("reply");
        ExitCode::SUCCESS
    } else {
        println!("silence");
        ExitCode::FAILURE
    }
}
