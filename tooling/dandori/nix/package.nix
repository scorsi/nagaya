{
  lib,
  buildGoModule,
  git,
  makeWrapper,
  nix-eval-jobs,
  src,
}:
buildGoModule {
  pname = "dandori";
  version = "0.1.0";
  inherit src;

  # Changes whenever go.sum does: set to lib.fakeHash and read the new value from the build error.
  vendorHash = "sha256-U/wgTp6I9aI73sKBpziHFylqC6T8vd4AZSYCDTKZBzI=";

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

  # dandori-cli builds the dandori binary. `dandori test` evaluates with nix-eval-jobs (ADR 0006);
  # nix itself is the machine's.
  postInstall = ''
    mv $out/bin/dandori-cli $out/bin/dandori
    wrapProgram $out/bin/dandori --prefix PATH : ${lib.makeBinPath [ nix-eval-jobs ]}
  '';

  meta = {
    description = "nagaya's build graph and test runner";
    mainProgram = "dandori";
  };
}
