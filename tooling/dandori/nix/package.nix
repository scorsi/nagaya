{
  lib,
  buildGoModule,
  git,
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

  # The CLI tests drive git repositories of their own.
  nativeCheckInputs = [ git ];

  preCheck = ''
    go vet ./...
  '';

  meta = {
    description = "nagaya's build graph and test runner";
    mainProgram = "dandori";
  };
}
