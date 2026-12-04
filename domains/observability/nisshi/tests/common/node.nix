# The store's machine of every system test: nisshi.service through the module on a 32 MiB
# tmpfs (the disk-full scenario fills it), driven by the test pusher, with zstdcat, jq,
# sha256sum and curl as the oracle (ADR 0011). `pusher` and `store-curl` hold the test's
# certificates and tokens; fixtures/ is at /etc/nisshi-fixtures.
{ pkgs, lib }:
retentionDays:
let
  certs = pkgs.runCommand "nisshi-test-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir $out && cd $out
    # A test CA and a leaf signed by it: rustls refuses a CA certificate as the server's own.
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=nisshi-test-ca \
      -keyout ca.key -out ca.pem
    openssl req -newkey rsa:2048 -nodes -subj /CN=localhost -keyout server.key -out server.csr
    openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
      -extfile <(printf 'subjectAltName=DNS:localhost,IP:127.0.0.1') -out server.pem
  '';
  # Also in common.lua.
  tokens = {
    node-a = "node-a-token";
    node-b = "node-b-token";
    reader = "reader-token";
  };
  sha = builtins.hashString "sha256";
  root = "/var/lib/nisshi";
  mib = 1024 * 1024;
  # The flake's package holds both binaries; dandori builds one target per crate.
  package = pkgs.symlinkJoin {
    name = "nisshi";
    paths = [
      pkgs.nisshi
      pkgs.nisshi-store
    ];
  };
  pusher = pkgs.writeShellScriptBin "pusher" ''
    exec nisshi-testpush --url https://127.0.0.1:9473 --ca ${certs}/ca.pem --node node-a \
      --other-node node-b --token-valid ${tokens.node-a} --token-other-node ${tokens.node-b} \
      --root ${root} --restart 'systemctl kill -s KILL nisshi; systemctl start nisshi' \
      --fill 'dd if=/dev/zero of=${root}/fill bs=1M count=28 status=none' --free 'rm ${root}/fill' "$@"
  '';
  store-curl = pkgs.writeShellScriptBin "store-curl" ''
    exec curl -sS --cacert ${certs}/ca.pem "$@"
  '';
in
{
  imports = [
    (import ../../nix/modules/module.nix {
      packages.${pkgs.stdenv.hostPlatform.system}.nisshi = package;
    })
  ];

  # virtualisation.fileSystems: qemu-vm replaces plain fileSystems with mkVMOverride.
  virtualisation.fileSystems.${root} = {
    device = "tmpfs";
    fsType = "tmpfs";
    options = [
      "size=32m"
      "mode=0750"
    ];
  };

  services.nisshi = {
    enable = true;
    listen = [ "127.0.0.1:9473" ];
    tls = {
      certFile = "${certs}/server.pem";
      keyFile = "${certs}/server.key";
    };
    tokens = {
      ${sha tokens.node-a} = "node:node-a";
      ${sha tokens.node-b} = "node:node-b";
      ${sha tokens.reader} = "reader";
    };
    diskReserve = 8 * mib;
    metrics.listen = "127.0.0.1:9474";
    inherit retentionDays;
  };

  environment.systemPackages = [
    pkgs.zstd
    pkgs.jq
    pkgs.curl
    pkgs.nisshi-testpush
    pusher
    store-curl
  ];
  environment.etc.nisshi-fixtures.source = ../../fixtures;
}
