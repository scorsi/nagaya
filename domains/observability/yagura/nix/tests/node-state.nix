{
  pkgs,
  self,
  masu,
  nisshi,
}:
let
  inherit (pkgs) lib;
  package = self.packages.${pkgs.stdenv.hostPlatform.system}.yagura;
  certs = pkgs.runCommand "yagura-node-state-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir "$out"
    cd "$out"
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=yagura-test-ca \
      -addext 'basicConstraints=critical,CA:TRUE' \
      -addext 'keyUsage=critical,keyCertSign,cRLSign' \
      -addext 'subjectKeyIdentifier=hash' -keyout ca.key -out ca.pem
    openssl req -newkey rsa:2048 -nodes -subj /CN=localhost -keyout leaf.key -out leaf.csr
    openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
      -extfile <(printf '%s\n' \
        'basicConstraints=critical,CA:FALSE' \
        'keyUsage=critical,digitalSignature,keyEncipherment' \
        'extendedKeyUsage=serverAuth' \
        'subjectAltName=DNS:localhost,IP:127.0.0.1' \
        'subjectKeyIdentifier=hash' \
        'authorityKeyIdentifier=keyid,issuer') -out leaf.pem
  '';
  reader = pkgs.writeText "yagura-test-reader" "test-reader-token";
  tokens = {
    ${builtins.hashString "sha256" "test-node-a"} = "node:node-a";
    ${builtins.hashString "sha256" "test-node-b"} = "node:node-b";
    ${builtins.hashString "sha256" "test-reader-token"} = "reader";
  };
  suite = pkgs.stdenvNoCC.mkDerivation {
    pname = "yagura-node-state-browser";
    inherit (package) version src pnpmDeps;
    nativeBuildInputs = [
      pkgs.nodejs_24
      pkgs.pnpm
      pkgs.pnpmConfigHook
    ];
    dontBuild = true;
    installPhase = ''
      mkdir -p "$out/apps/yagura"
      cp -a node_modules "$out/"
      cp -a apps/yagura/node_modules "$out/apps/yagura/"
      cp ${./browser.mjs} "$out/apps/yagura/browser.mjs"
    '';
  };
  browser = "env PLAYWRIGHT_BROWSERS_PATH=${pkgs.playwright-driver.browsers} PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS=true node ${suite}/apps/yagura/browser.mjs";
in
pkgs.testers.runNixOSTest {
  name = "yagura-node-state";
  nodes.machine = {
    imports = [
      self.nixosModules.default
      masu.nixosModules.default
      nisshi.nixosModules.default
    ];
    virtualisation.memorySize = 2048;
    virtualisation.cores = 2;
    services.masu = {
      enable = true;
      listen = [ "127.0.0.1:9472" ];
      tls = {
        certFile = "${certs}/leaf.pem";
        keyFile = "${certs}/leaf.key";
      };
      diskReserve = 1024 * 1024;
      inherit tokens;
    };
    services.nisshi = {
      enable = true;
      listen = [ "127.0.0.1:9473" ];
      tls = {
        certFile = "${certs}/leaf.pem";
        keyFile = "${certs}/leaf.key";
      };
      diskReserve = 1024 * 1024;
      inherit tokens;
    };
    services.yagura = {
      enable = true;
      origin = "http://localhost:9480";
      silentSeconds = 60;
      masu = {
        url = "https://localhost:9472";
        tokenFile = "${reader}";
        caFile = "${certs}/ca.pem";
      };
      nisshi = {
        url = "https://localhost:9473";
        tokenFile = "${reader}";
        caFile = "${certs}/ca.pem";
      };
    };
    environment.systemPackages = [
      pkgs.nodejs_24
      pkgs.python3
      pkgs.protobuf
      pkgs.zstd
      pkgs.curl
      pkgs.jq
    ];
  };
  testScript = ''
    import json

    machine.wait_for_unit("masu.service")
    machine.wait_for_unit("nisshi.service")
    machine.wait_for_unit("yagura.service")
    for port in [9472, 9473, 9480]:
        machine.wait_for_open_port(port)

    with subtest("genuine pushes and reader status through both real stores"):
        for store, proto in [("masu", "${masu.lib.proto}"), ("nisshi", "${nisshi.lib.proto}")]:
            for node, paused in [("node-a", "true"), ("node-b", "false")]:
                machine.succeed(f"python3 ${./push.py} {store} {node} {paused} {proto} ${certs}/ca.pem")
            port = 9472 if store == "masu" else 9473
            status = json.loads(machine.succeed(f"curl -fsS --cacert ${certs}/ca.pem -H 'Authorization: Bearer test-reader-token' https://localhost:{port}/v1/status"))
            assert len(status["streams"]) == 2, status
            assert all(stream["ackedSeq"] == "1" for stream in status["streams"]), status
            assert status["agents"]["node-a"]["paused"] is True, status
            assert status["agents"]["node-b"]["paused"] is False, status
            assert status["diskReserveBytes"] == "1048576", status
            assert int(status["diskFreeBytes"]) > int(status["diskReserveBytes"]), status

    with subtest("real passkey enrollment and packaged SSR show current delivery and pause"):
        machine.succeed("runuser -u yagura -- env ORIGIN=http://localhost:9480 YAGURA_STATE_DIRECTORY=/var/lib/yagura ${package}/bin/yagura enroll > /tmp/yagura-enrollment")
        machine.succeed("${browser} enroll")
        page = machine.succeed("cat /tmp/yagura-page.txt")
        assert page.count("reserve: 1048576 bytes") == 2, page
        assert machine.succeed("stat -c %a /var/lib/yagura/state.json").strip() == "600"

    with subtest("no new pushes makes both real streams silent"):
        # Lower only the UI's threshold; the real commit times and stored records stay untouched.
        machine.succeed("mkdir -p /run/systemd/system/yagura.service.d && printf '[Service]\\nEnvironment=YAGURA_SILENT_SECONDS=1\\n' > /run/systemd/system/yagura.service.d/silence.conf")
        machine.succeed("systemctl daemon-reload && systemctl restart yagura")
        machine.wait_for_open_port(9480)
        machine.sleep(2)
        machine.succeed("${browser} silent")

    with subtest("stopping a real store shows unknown while the other remains readable"):
        machine.succeed("systemctl stop nisshi.service")
        machine.succeed("${browser} unreachable")
        machine.succeed("systemctl start nisshi.service")
        machine.wait_for_open_port(9473)
        machine.succeed("${
          masu.packages.${pkgs.stdenv.hostPlatform.system}.masu
        }/bin/masu-store verify --root /var/lib/masu")
        machine.succeed("${
          nisshi.packages.${pkgs.stdenv.hostPlatform.system}.nisshi
        }/bin/nisshi verify /var/lib/nisshi")
  '';
}
