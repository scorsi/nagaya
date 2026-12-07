{
  lib,
  buildGoModule,
  git,
  makeWrapper,
  nix-eval-jobs,
  crate2nix,
  cargo,
  rustc,
  src,
}:
buildGoModule {
  pname = "dandori";
  # The product's one version (ADR 0002), read from its VERSION file.
  version = lib.trim (lib.fileContents (src + "/VERSION"));
  inherit src;

  # Changes whenever go.sum does: set to lib.fakeHash and read the new value from the build error.
  vendorHash = "sha256-h3Dl5ZtDCeOGVeBeKks3D1bB+SjXwIYY/l+H7rkJTjs=";

  ldflags = [
    "-s"
    "-w"
  ];

  nativeBuildInputs = [ makeWrapper ];

  # The CLI tests drive git repositories of their own.
  nativeCheckInputs = [ git ];

  preCheck = ''
    go vet ./...
  '';

  # dandori-cli builds the dandori binary. `dandori test` evaluates with nix-eval-jobs (ADR 0006)
  # and generates Cargo workspaces' crate graphs with crate2nix and cargo metadata (ADR 0004);
  # nix itself is the machine's.
  postInstall = ''
    mv $out/bin/dandori-cli $out/bin/dandori
    wrapProgram $out/bin/dandori --prefix PATH : ${
      lib.makeBinPath [
        nix-eval-jobs
        crate2nix
        cargo
        rustc
      ]
    }
  '';

  meta = {
    description = "nagaya's build graph and test runner";
    mainProgram = "dandori";
  };
}
