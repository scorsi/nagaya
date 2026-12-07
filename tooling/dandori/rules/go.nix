# Go targets (ADR 0004). A go_module is its go.mod and go.sum, with its third-party modules
# downloaded once into a module proxy keyed by both files; a go_library is its sources merged
# with its dependencies'; a go_binary or a go_test compiles that tree in its module.
{
  pkgs,
  name,
  drvName,
  kind,
  pkg,
  srcs,
  srcPaths,
  sources,
  deps,
  attrs,
  ...
}:
let
  inherit (pkgs) lib;

  # A VERSION file among the target's files or its deps' (the `version` files target of the
  # product's root): the binary's version, set as `main.version` as the Nix packages of the Go
  # products do (ADR 0002: one version per product).
  versionFile = lib.findFirst (p: baseNameOf p == "VERSION") null (
    srcPaths ++ lib.concatMap (d: d.dandoriPaths or [ ]) deps
  );
  version = lib.optionalString (versionFile != null) (
    lib.trim (lib.fileContents "${sources [ versionFile ]}/${versionFile}")
  );

  # The target's sources and its dependencies' trees, at their repository paths, into $tree.
  merge = ''
    tree=$TMPDIR/tree
    mkdir -p $tree
    for d in ${lib.escapeShellArgs (lib.optional (srcs != null) srcs ++ deps)}; do
      cp -rT --no-preserve=mode "$d" $tree
    done
  '';

  # A tree's module: the closest directory above the package with a go.mod.
  compile = script: ''
    ${merge}
    mod=${lib.escapeShellArg pkg}
    while [ ! -e "$tree/$mod/go.mod" ]; do
      [ "$mod" != . ] || { echo "no go.mod above ${pkg}" >&2; exit 1; }
      mod=$(dirname "$mod")
    done
    rel=${lib.escapeShellArg pkg}
    rel=''${rel#"$mod"}
    rel=./''${rel#/}
    cd "$tree/$mod"
    export HOME=$TMPDIR GOCACHE=$TMPDIR/cache GOPATH=$TMPDIR/go GOTOOLCHAIN=local GOSUMDB=off
    export GOPROXY=file://$(cat .dandori-goproxy) CGO_ENABLED=0
    ${script}
  '';

  proxy = pkgs.stdenvNoCC.mkDerivation {
    name = "${drvName}-go-modules";
    src = srcs;
    nativeBuildInputs = [
      pkgs.go
      pkgs.cacert
    ];
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    # Changes whenever go.mod or go.sum does: set to "" and read the new value from the error.
    outputHash = attrs.modules_hash;
    buildPhase = ''
      cd ${lib.escapeShellArg pkg}
      export HOME=$TMPDIR GOPATH=$TMPDIR/go GOTOOLCHAIN=local
      go mod download all
      # As nixpkgs' proxyVendor: the download cache is a module proxy, sumdb isn't reproducible.
      rm -rf $GOPATH/pkg/mod/cache/download/sumdb
      cp -r $GOPATH/pkg/mod/cache/download $out
    '';
    dontInstall = true;
    dontFixup = true;
  };

  bin = attrs.bin or name;

  tools = map (t: pkgs.${t}) (attrs.tools or [ ]);
  run = pkgs.runCommand drvName;
in
{
  go_module = run { } ''
    ${merge}
    echo ${proxy} > $tree/${lib.escapeShellArg pkg}/.dandori-goproxy
    cp -r $tree $out
  '';

  go_library = run { } ''
    ${merge}
    cp -r $tree $out
  '';

  # The tests find a binary's package under the binary's name (`pkgs.genkan`), as they do a Rust
  # crate's. With a VERSION file in reach, the package carries the version and the binary prints
  # it (`main.version`).
  go_binary =
    (run { nativeBuildInputs = [ pkgs.go ]; } (compile ''
      go build -trimpath -ldflags "-s -w${
        lib.optionalString (version != "") " -X main.version=${version}"
      }" -o $out/bin/${lib.escapeShellArg bin} "$rel"
    ''))
    // {
      dandoriBin = bin;
    }
    // (lib.optionalAttrs (version != "") { inherit version; });

  # The output is the proof the tests passed.
  go_test = run { nativeBuildInputs = [ pkgs.go ] ++ tools; } (compile ''
    go vet "$rel"
    go test "$rel"
    touch $out
  '');
}
.${kind} or (throw "rules/go.nix: unknown kind ${kind}")
