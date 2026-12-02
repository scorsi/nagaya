{
  lib,
  stdenvNoCC,
  nodejs_24,
  pnpm,
  fetchPnpmDeps,
  pnpmConfigHook,
  makeWrapper,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "yagura";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../package.json
      ../pnpm-workspace.yaml
      ../pnpm-lock.yaml
      ../apps/yagura/package.json
      ../apps/yagura/tsconfig.json
      ../apps/yagura/vite.config.ts
      ../apps/yagura/server
      ../apps/yagura/src
      ../apps/yagura/static
      ../apps/yagura/tests
    ];
  };
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 4;
    hash = "sha256-e/QL7cCSvyOaOQSIq/jg8Xy6vME7y4uRTMRvULQMxVY=";
  };
  nativeBuildInputs = [
    nodejs_24
    pnpm
    pnpmConfigHook
    makeWrapper
  ];
  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    pnpm check
    pnpm test
    runHook postCheck
  '';
  installPhase = ''
    runHook preInstall
    pnpm --filter @yagura/app deploy --prod --offline "$out/share/yagura"
    makeWrapper ${nodejs_24}/bin/node "$out/bin/yagura" --add-flags "$out/share/yagura/server/cli.ts"
    makeWrapper ${nodejs_24}/bin/node "$out/bin/yagura-server" --add-flags "$out/share/yagura/build/index.js"
    runHook postInstall
  '';
  meta.mainProgram = "yagura";
})
