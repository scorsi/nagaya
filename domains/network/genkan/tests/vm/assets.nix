{ pkgs }:
let
  certs = pkgs.runCommand "genkan-test-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir $out && cd $out
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=genkan-test-ca \
      -keyout ca.key -out ca.pem
    for leaf in first rotated; do
      openssl req -newkey rsa:2048 -nodes -subj /CN=$leaf -keyout $leaf.key -out $leaf.csr
      openssl x509 -req -in $leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
        -extfile <(printf 'subjectAltName=DNS:app.test,DNS:site.test,DNS:grpc.test') -out $leaf.pem
    done
  '';

  site = pkgs.runCommand "genkan-test-site" { } ''
    mkdir -p $out/docs $out/bare
    echo home > $out/index.html
    echo docs > $out/docs/index.html
    echo x > $out/bare/x.txt
  '';

  # A gRPC backend and client by hand (stdlib Go, built here; excluded from the package by its tag).
  probe = pkgs.runCommand "h2c-probe" { nativeBuildInputs = [ pkgs.go ]; } ''
    export HOME=$TMPDIR GOCACHE=$TMPDIR/go-cache CGO_ENABLED=0
    cp ${../../nix/h2c-probe.go} probe.go
    go build -o $out/bin/h2c-probe probe.go
  '';
in
{
  inherit
    certs
    site
    probe
    ;
  backend = "${pkgs.backend}/bin/backend";
}
