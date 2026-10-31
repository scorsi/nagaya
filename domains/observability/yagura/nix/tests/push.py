"""Push a real protobuf/zstd batch using the store's published proto, not test state files."""
import datetime
import json
import ssl
import subprocess
import sys
import time
import urllib.request

store, node, paused, proto, certificate = sys.argv[1:]
stream = bytes([1 if node == "node-a" else 2]) * 16
record = {
    "v": 1,
    "ts": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000000000Z"),
    "node": node,
    "service": "test-service",
    "stream": stream.hex(),
    "seq": 1,
}
if store == "masu":
    record.update(up=True, dur_us=5, content_type="text/plain; version=0.0.4", body="test_value 1\n")
    port = 9472
else:
    record.update(level="info", event="test", msg="a real log push")
    port = 9473
record_bytes = json.dumps(record, separators=(",", ":"))
wire_stream = "".join(f"\\{byte:03o}" for byte in stream)
text = f'node: "{node}" stream_id: "{wire_stream}" first_seq: 1 records: {json.dumps(record_bytes)}\n'
text += f'status {{ version: "vm-node-state" spool_bytes: 1024 spool_limit_bytes: 4096 paused: {paused} oldest_unacked_ns: {time.time_ns()} }}\n'
protobuf = subprocess.check_output(["protoc", f"--encode={store}.v1.PushRequest", f"--proto_path={proto}", f"{store}/v1/ingest.proto"], input=text.encode())
body = subprocess.check_output(["zstd", "-q", "-c"], input=protobuf)
request = urllib.request.Request(f"https://localhost:{port}/v1/push", data=body, headers={
    "Authorization": f"Bearer test-{node}",
    "Content-Type": "application/x-protobuf",
    "Content-Encoding": "zstd",
})
with urllib.request.urlopen(request, context=ssl.create_default_context(cafile=certificate)) as response:
    assert response.status == 200
    assert response.read() == b"\x08\x01", "store did not acknowledge sequence 1"
print(f"{store}: committed {node} sequence 1 (paused={paused})")
