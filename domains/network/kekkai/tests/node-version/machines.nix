# v0.0's trivial integration test (0020, 0022), ported from nix/tests/node-version.nix: the module
# installs kekkai-node and it prints VERSION.
_: {
  machine = {
    imports = [ ../../nix/modules/node.nix ];
    services.kekkai-node = {
      enable = true;
      # The service is not exercised here (see two-nodes); the key file may stay absent.
      privateKeyFile = "/run/kekkai-test-key";
      addresses = [ "10.77.0.1/32" ];
    };
  };
}
