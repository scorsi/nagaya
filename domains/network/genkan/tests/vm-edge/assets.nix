{ pkgs }:
let
  certs = pkgs.runCommand "genkan-edge-test-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir $out && cd $out
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=genkan-test-ca \
      -keyout ca.key -out ca.pem
    openssl req -newkey rsa:2048 -nodes -subj /CN=homelab -keyout leaf.key -out leaf.csr
    openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
      -extfile <(printf 'subjectAltName=DNS:app.test,DNS:internal.test') -out leaf.pem
  '';
in
{
  inherit certs;
  backend = "${pkgs.backend}/bin/backend";
  sshBackend = "${pkgs.ssh_backend}/bin/ssh_backend";
  sshClient = "${pkgs.ssh_client}/bin/ssh_client";
}
