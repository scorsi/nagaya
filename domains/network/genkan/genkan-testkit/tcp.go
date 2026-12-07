package main

import (
	"fmt"
	"io"
	"net"
	"time"
)

// tcpEcho stands in for git SSH: it reads to the client's half-close, answers with what it read
// and the address it was reached from, then closes. Connections are served one at a time.
func tcpEcho() error {
	ln, err := net.Listen("tcp", "0.0.0.0:2222")
	if err != nil {
		return err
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

// tcpClient sends its message to tcp-echo, through genkan's passthrough in the edge tests, and
// prints the answer. One deadline of 10 s covers the whole exchange, not only the connection.
func tcpClient(host string) error {
	conn, err := net.DialTimeout("tcp", net.JoinHostPort(host, "2222"), 10*time.Second)
	if err != nil {
		return err
	}
	defer conn.Close()
	if err := conn.SetDeadline(time.Now().Add(10 * time.Second)); err != nil {
		return err
	}
	tcp, ok := conn.(*net.TCPConn)
	if !ok {
		return fmt.Errorf("not a TCP connection: %T", conn)
	}
	if _, err := tcp.Write([]byte("ping")); err != nil {
		return err
	}
	// Half-close: the server reads until EOF before it replies.
	if err := tcp.CloseWrite(); err != nil {
		return err
	}
	reply, err := io.ReadAll(tcp)
	if err != nil {
		return err
	}
	fmt.Print(string(reply))
	return nil
}
