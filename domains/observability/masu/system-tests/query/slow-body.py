# A slow authenticated request body cannot outlive masu-query's wall deadline: 503
# query-timeout between 8 and 14 s. Run on the machine: slow-body.py CA_PEM TOKEN.
import socket
import ssl
import sys
import time

ca, token = sys.argv[1], sys.argv[2]
context = ssl.create_default_context(cafile=ca)
with context.wrap_socket(socket.create_connection(("127.0.0.1", 9474)), server_hostname="localhost") as stream:
    stream.settimeout(15)
    stream.sendall(
        b"POST /v1/query HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer "
        + token.encode()
        + b"\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{"
    )
    start = time.monotonic()
    response = b""
    while data := stream.recv(4096):
        response += data
    elapsed = time.monotonic() - start
    assert 8 <= elapsed < 14, elapsed
    assert b"503" in response.split(b"\r\n", 1)[0], response
    assert b"query-timeout" in response, response
