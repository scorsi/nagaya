package main

import (
	"fmt"
	"net/http"
)

func main() {
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		body := fmt.Sprintf("host=%s for=%s proto=%s fhost=%s",
			r.Host,
			r.Header.Get("X-Forwarded-For"),
			r.Header.Get("X-Forwarded-Proto"),
			r.Header.Get("X-Forwarded-Host"),
		)
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(body))
	})
	_ = http.ListenAndServe("127.0.0.1:8080", nil)
}
