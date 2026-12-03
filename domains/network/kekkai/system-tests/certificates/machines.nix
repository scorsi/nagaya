# v1.0 acceptance (docs/milestones.md, ADR 0034, spec §4.2 to §4.4), ported from
# nix/tests/certificates.nix: C, listed in no configuration, initiates to A and pings it on the
# strength of its certificate; an expired certificate, one from another CA, one binding another
# key and a revoked one are refused without a reply; adding C to A's deny list and reloading
# cuts C at once. The log and metric validation (nisshi, masu) stays in the VM test until their
# validators are dandori targets.
#
# The CA and the certificates are made when the test runs, on a, by the kekkai CLI
# (kekkai-test-pki): a certificate made at build time would age in the store and expire under a
# later run. So each node's /etc/kekkai/node.toml is written by the script: the module's file
# (data.nix) plus a `[pki]` section. A node never sends a certificate that does not bind its own
# key (spec §4.2), so that message 1 is forged by forge-init.py.
{ pkgs, lib }:
let
  keys = builtins.fromJSON (builtins.readFile ../keys.json);
  # c uses the "kekkai 1" vector; the forger x the lighthouse vector, unknown to everyone.
  key =
    n:
    keys.${
      if n == "c" then
        "stranger"
      else if n == "x" then
        "lighthouse"
      else
        n
    };
  number = {
    a = 1;
    c = 3;
    x = 9;
  };
  underlay = n: "192.168.1.${toString number.${n}}";
  overlay4 = n: "10.77.0.${toString number.${n}}";
  overlay6 = n: "fd77::${toString number.${n}}";

  # Run on a by the script: makes the test CA, another CA and the certificates in directory $1.
  makePki = pkgs.writeShellApplication {
    name = "kekkai-test-pki";
    runtimeInputs = [
      pkgs.kekkai
      pkgs.libfaketime
      pkgs.coreutils
      pkgs.gnused
      pkgs.gnugrep
    ];
    text = ''
      mkdir -p "$1" && cd "$1"
      kekkai ca keygen > ca.seed 2>/dev/null
      kekkai ca keygen > other.seed 2>/dev/null
      kekkai ca pubkey < ca.seed > ca.pub
      kekkai ca pubkey < other.seed > other.pub
      sign() { # NAME KEY NUMBER SEED [OPTION...]
        local name=$1 key=$2 n=$3 seed=$4
        shift 4
        kekkai cert sign --key "$key" --name "$name" \
          --address "10.77.0.$n" --address "fd77::$n" "$@" < "$seed"
      }
      # Inside the 30-day warning of spec §4.2.
      sign a ${(key "a").public} 1 ca.seed --days 20 > a.cert
      sign c ${(key "c").public} 3 ca.seed > c.cert
      sign c ${(key "c").public} 3 other.seed > c-other-ca.cert
      sign c ${(key "c").public} 3 ca.seed --group revoked > c-revoked.cert
      # Expired whatever the clock, so the only certificate signed in the past.
      faketime '2020-01-01 00:00:00' kekkai cert sign --key ${(key "c").public} --name c \
        --address 10.77.0.3 --address fd77::3 --days 1 < ca.seed > c-expired.cert
      sign x ${(key "x").public} 9 ca.seed > x.cert
      show() { kekkai cert show --ca "$(cat ca.pub)" < "$1"; }
      show c-revoked.cert | sed -n 's/^deny_cert: //p' > c-revoked.deny
      show c.cert | sed -n 's/^deny_key: //p' > c-key.deny
      # Each certificate is what the test takes it for.
      for c in a c c-revoked x; do show "$c.cert" > /dev/null; done
      [ "$(show c-expired.cert 2>&1 >/dev/null)" = "kekkai: certificate expired" ]
      [ "$(show c-other-ca.cert 2>&1 >/dev/null)" = "kekkai: certificate bad_signature" ]
      grep -q '^cert:' c-revoked.deny && grep -q '^key:' c-key.deny
    '';
  };

  forge = pkgs.writers.writePython3Bin "forge-init" {
    libraries = [ pkgs.python3Packages.noiseprotocol ];
    # The script's comment lines are long; the rest is checked.
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ./forge-init.py);

  node = name: peers: {
    imports = [ ../../nix/modules/node.nix ];
    # Only the address the test gives, IPv4 only.
    networking.interfaces.eth1 = {
      ipv4.addresses = lib.mkForce [
        {
          address = underlay name;
          prefixLength = 24;
        }
      ];
      ipv6.addresses = lib.mkForce [ ];
    };
    networking.firewall.allowedUDPPorts = [ 4802 ];
    environment.systemPackages = [
      pkgs.curl
      pkgs.tcpdump
      makePki
      forge
    ];
    # Stands in for the sops-nix secret (0017).
    environment.etc."kekkai/key" = {
      text = (key name).private + "\n";
      mode = "0400";
      user = "kekkai";
      group = "kekkai";
    };
    services.kekkai-node = {
      enable = true;
      privateKeyFile = "/etc/kekkai/key";
      addresses = [
        "${overlay4 name}/32"
        "${overlay6 name}/128"
      ];
      peers = lib.genAttrs peers (n: {
        publicKey = (key n).public;
        addresses = [
          "${overlay4 n}/32"
          "${overlay6 n}/128"
        ];
        endpoints = [ "${underlay n}:4802" ];
      });
      metrics.listen = "127.0.0.1:9480";
    };
    # The script writes the file, `[pki]` included, then starts the daemon.
    environment.etc."kekkai/node.toml".enable = false;
    systemd.services.kekkai-node.wantedBy = lib.mkForce [ ];
  };
in
{
  # Lists nobody.
  a = node "a" [ ];
  # Lists a.
  c = node "c" [ "a" ];
}
