# O1 task 17: the internal TLS boundary (ADRs 0006, 0008, 0010, 0012 and 0014), ported from
# nix/test-tls-boundary.nix; a VM test: the client adds, signs, deletes and substitutes store
# paths in its own store. `cache` runs oroshi on loopback behind nginx: a TLS internal listener
# on the internal network (vlan 1) and a public listener with no route to oroshi (vlan 2).
# `client` is an internal peer; `outside` sits on the public network.
{ pkgs, lib }:
let
  # Test driver addressing: 192.168.<vlan>.<node number>, nodes numbered by name.
  internalAddress = "192.168.1.1";
  publicAddress = "192.168.2.1";
  signingKey = ../../nix/fixtures/tls-boundary/signing.sec;
  publicKey = lib.fileContents ../../nix/fixtures/tls-boundary/signing.pub;
  token = "oroshi-tls-boundary-write-token";
  tls = pkgs.runCommand "oroshi-tls-boundary-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir "$out" && cd "$out"
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 \
      -subj /CN=oroshi-test-ca -keyout ca.key -out ca.pem
    openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
      -subj /CN=oroshi.example.org -keyout server.key -out server.csr
    printf 'subjectAltName=DNS:oroshi.example.org\n' > ext
    openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
      -extfile ext -out server.pem
  '';
  peer = {
    security.pki.certificateFiles = [ "${tls}/ca.pem" ];
    networking.hosts.${internalAddress} = [ "oroshi.example.org" ];
    environment.systemPackages = [ pkgs.curl ];
  };
in
{
  cache = {
    imports = [ (import ../oroshi.nix pkgs) ];
    virtualisation.vlans = [
      1
      2
    ];
    services.oroshi = {
      enable = true;
      # Default listen: 127.0.0.1:8080, reachable only by the co-located proxy.
      metrics.listen = "127.0.0.1:9000";
      storage.maxBytes = 1073741824;
      tokens.uploader = {
        sha256 = builtins.hashString "sha256" token;
        scopes = [ "nix:write" ];
      };
      nix.trustedKeys = [ publicKey ];
    };
    services.nginx = {
      enable = true;
      # HTTP/1.1 upstream and a 60 s proxy timeout, matching ADR 0010's idle timeout.
      recommendedProxySettings = true;
      virtualHosts.internal = {
        serverName = "oroshi.example.org";
        listen = [
          {
            addr = internalAddress;
            port = 443;
            ssl = true;
          }
        ];
        onlySSL = true;
        sslCertificate = "${tls}/server.pem";
        sslCertificateKey = "${tls}/server.key";
        locations."/".proxyPass = "http://127.0.0.1:8080";
        # ADR 0010: stream bodies without a total size limit.
        extraConfig = ''
          client_max_body_size 0;
          proxy_request_buffering off;
          proxy_buffering off;
        '';
      };
      virtualHosts.public = {
        serverName = "oroshi.example.org";
        listen = [
          {
            addr = publicAddress;
            port = 80;
          }
        ];
        locations."/".return = "404";
      };
    };
    # nginx binds the vlan addresses, which may come up after it starts.
    boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;
    # The firewall, per interface, is the network boundary: eth1 internal, eth2 public.
    networking.firewall.interfaces.eth1.allowedTCPPorts = [ 443 ];
    networking.firewall.interfaces.eth2.allowedTCPPorts = [ 80 ];
    environment.systemPackages = [
      pkgs.curl
      pkgs.iptables
      # The log and metric validators (ADR 0012).
      pkgs.nisshi
      pkgs.masu
    ];
  };

  client = {
    imports = [ peer ];
    virtualisation.vlans = [ 1 ];
    nix.settings = {
      experimental-features = [ "nix-command" ];
      substituters = lib.mkForce [ ];
      trusted-public-keys = lib.mkForce [ publicKey ];
      ssl-cert-file = "/etc/ssl/certs/ca-certificates.crt";
    };
    environment.etc."oroshi-signing.sec".source = signingKey;
    # Only uploads pass this file; reads stay anonymous.
    environment.etc."oroshi-upload.netrc".text = ''
      machine oroshi.example.org login uploader password ${token}
    '';
  };

  outside = {
    imports = [ peer ];
    virtualisation.vlans = [ 2 ];
    # A public peer that knows the internal address and routes to it through the cache.
    networking.interfaces.eth1.ipv4.routes = [
      {
        address = "192.168.1.0";
        prefixLength = 24;
        via = publicAddress;
      }
    ];
  };
}
