// genkan-testkit holds the programs genkan's system tests run, one subcommand each: an HTTP echo
// backend, a TCP echo backend and its client, and the h2c gRPC stand-in of ADR 0016. Never
// deployed.
//
//	genkan-testkit http-echo
//	genkan-testkit tcp-echo
//	genkan-testkit tcp-client <host>
//	genkan-testkit h2c server <addr>
//	genkan-testkit h2c client <addr> <host> <ca> <silence>
package main

import (
	"fmt"
	"os"
	"time"
)

func main() {
	var err error
	switch {
	case len(os.Args) == 2 && os.Args[1] == "http-echo":
		err = httpEcho()
	case len(os.Args) == 2 && os.Args[1] == "tcp-echo":
		err = tcpEcho()
	case len(os.Args) == 3 && os.Args[1] == "tcp-client":
		err = tcpClient(os.Args[2])
	case len(os.Args) == 4 && os.Args[1] == "h2c" && os.Args[2] == "server":
		err = h2cServer(os.Args[3])
	case len(os.Args) == 7 && os.Args[1] == "h2c" && os.Args[2] == "client":
		var silence time.Duration
		if silence, err = time.ParseDuration(os.Args[6]); err == nil {
			err = h2cClient(os.Args[3], os.Args[4], os.Args[5], silence)
		}
	default:
		err = fmt.Errorf("usage: genkan-testkit http-echo | tcp-echo | tcp-client <host> | " +
			"h2c server <addr> | h2c client <addr> <host> <ca> <silence>")
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
