package main

import (
	"io"
	"net"
)

func main() {
	ln, err := net.Listen("tcp", "0.0.0.0:2222")
	if err != nil {
		panic(err)
	}
	for {
		conn, err := ln.Accept()
		if err != nil {
			continue
		}
		data, _ := io.ReadAll(conn)
		host, _, err := net.SplitHostPort(conn.RemoteAddr().String())
		if err != nil {
			host = conn.RemoteAddr().String()
		}
		_, _ = conn.Write(append(append(data, []byte(" from ")...), []byte(host)...))
		conn.Close()
	}
}
