# kajiba-ui (0006, 0146): the static SvelteKit SPA bundle, shipped as its own artifact and
# served by kajiba-server with `--ui-dir` (the NixOS module passes it). Part of the pnpm
# workspace (pnpm-workspace.yaml at repo root), hence the repo-root src and the
# `--filter` build rather than a self-contained kajiba-ui source tree.
{
  lib,
  root ? ../..,
  stdenvNoCC,
  nodejs,
  pnpm,
  fetchPnpmDeps,
  pnpmConfigHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "kajiba-ui";
  version = lib.trim (builtins.readFile (root + "/VERSION"));

  src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/pnpm-workspace.yaml")
      (root + "/pnpm-lock.yaml")
      (root + "/kajiba-ui/package.json")
      (root + "/kajiba-ui/vite.config.ts")
      (root + "/kajiba-ui/dev-proxy.js")
      (root + "/kajiba-ui/tsconfig.json")
      (root + "/kajiba-ui/src")
      (root + "/kajiba-ui/tests")
      (root + "/kajiba-ui/static")
    ];
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 4;
    hash = "sha256-kdSCpUtISvy5EDTrjShNmZOdKQmjIfqL/iLhgQkCqtw=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm
    pnpmConfigHook
  ];

  buildPhase = ''
    runHook preBuild
    pnpm --filter kajiba-ui build
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    pnpm --filter kajiba-ui check
    (cd kajiba-ui && node --test tests/*.test.js)
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    cp -r kajiba-ui/build $out
    runHook postInstall
  '';
})
