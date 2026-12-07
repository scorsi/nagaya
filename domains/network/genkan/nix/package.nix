{
  lib,
  buildGoModule,
  src,
}:
buildGoModule (finalAttrs: {
  pname = "genkan";
  # The product's one version (ADR 0002), read from its VERSION file.
  version = lib.trim (lib.fileContents (src + "/VERSION"));
  inherit src;
  # The directory and the target are genkan-server (ADR 0002); the binary keeps its name.
  postInstall = ''
    mv $out/bin/genkan-server $out/bin/genkan
  '';

  # One binary: the libraries are compiled into it (ADR 0002).
  subPackages = [ "genkan-server" ];

  # Changes whenever go.sum does: set to lib.fakeHash and read the new value from the build error.
  vendorHash = "sha256-lazNc0oICMLE52AZoFEdqMQxWgewUazg9kQP4BPUoE8=";

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}" # genkan_build_info and the start event
  ];

  # `nix flake check` runs this phase: vet every package first, then the default check phase,
  # which tests the subPackages (genkan-server).
  preCheck = ''
    go vet ./...
  '';

  meta = {
    description = "Reverse proxy for a Nix-managed homelab";
    homepage = "https://github.com/scorsi/genkan";
    license = lib.licenses.asl20;
    mainProgram = "genkan";
  };
})
