# ADR 0003 — No product flakes: one flake, one flake-parts module per product

Status: Accepted — 2026-12-05

## Context

Every product, and sekkeizu and kiso, is a sub-flake (`<p>/flake.nix`) that the root flake takes
as a `path:./<p>` input and overrides through `follows`. Nineteen sub-flakes still declare their
own inputs, with URLs and branches (`nixpkgs-26.05-darwin`, crane, flake-parts) and paths to each
other (`path:../masu`), that the root's `follows` override everywhere: dead declarations that
can drift from the root's without anyone noticing, and one more place to edit per input.

What a sub-flake brings is mostly gone already:

- standalone use (`nix build ./masu`) is forbidden: it locks a stray `<p>/flake.lock`;
- its input versions are overridden by the root's;
- its outputs are renamed by the root (`node` → `kekkai-node`) into one namespace;
- its dependencies are declared, and checked, by dandori's BUILD files;
- no other repository consumes a product: the monorepo is not split, nor mirrored per product.

And it costs: a lock node and a block of `follows` per product, `self` being the whole
repository's source (a rebuild per commit wherever it is interpolated), and `path:../<p>` inputs
that break whenever a product moves, which the reorganization into domains will do.

## Decision

- **The root `flake.nix` is the only flake.** It declares every input once and builds its outputs
  with flake-parts (`mkFlake`), importing one module per product.
- **A product's Nix entry point is `<p>/nix/flake-module.nix`**, a flake-parts module: it takes
  `inputs`, `self` (the root flake) and `config` as any module does, and declares its outputs
  under the names the root exposes today:
  - per system: `packages.<p>` and `packages.<p>-<name>`, `checks.<p>-<name>`, `devShells.<p>`,
    `apps.<p>-<name>` and `apps.<p>-fmt` (its formatter, for the products not yet on
    `dandori fmt`);
  - flake-wide: `nixosModules.<p>` and `nixosModules.<p>-<name>` (`kajiba-server`, `hanko-ca`,
    `annai-resolver`), `darwinModules.<p>-<name>`, `homeModules.<p>`, `overlays.<p>`, and
    `lib.<p>.<name>` for everything else (`lib.masu.proto`, `lib.nisshi.validateLogs`,
    `lib.nuri.schemes.yukiyo`).
- **A product reaches another through `self`**: `self.nixosModules.masu`, `self.lib.masu.proto`,
  `self.packages.${system}.nisshi`. The rule on sources is unchanged: never interpolate `self`,
  only path literals and `lib.fileset`.
- **No `flake.nix` and no `flake.lock` below the root.** sekkeizu and kiso, already flake-parts
  modules inside, are imported by the root too, until their dissolution into `platform/` and
  `machines/`.

## Consequences

- The conversion is made product by product, consumers first: a converted module still reads a
  sub-flake through `inputs.<p>`, a sub-flake cannot read a module. The root goes to flake-parts
  first, then sekkeizu and kiso, hanko, the products using masu and nisshi, and masu, nisshi and
  kanna last: in between, the root imports the converted modules and keeps the other sub-flakes
  as inputs.
- What proves a step: the hosts' `system.build.toplevel` drvPaths and the checks' drvPaths
  unchanged, except for the derivations that interpolated a sub-flake's `self` (expected to
  rebuild once, then no longer on every commit).
- Output names stay: `.#kekkai`, `.#checks.x86_64-linux.azukari-*`, `nix develop .#kekkai`,
  `nix run ..#<p>-fmt`. Flake-wide outputs gain the product's name (`nixosModules.default` of
  masu becomes `nixosModules.masu`), which only sekkeizu and the products' tests consume.
- A product whose treefmt is still a root check builds it with `treefmt-nix.lib.evalModule` in its
  module: flake-parts holds one `treefmt` per flake.
- `self.rev`, `self.dirtyRev` and `self.lastModified`, read by sekkeizu (hosts'
  `configurationRevision`, annai's zone serial), become the repository's (a `path:` input has no
  rev).
- The root `CLAUDE.md` Nix section loses its sub-flake rules (`follows`, stray `flake.lock`,
  `"${masu}/…"`); the products' `CLAUDE.md` and READMEs drop `nix develop`/`nix run` from their
  directory and the `github:scorsi/<p>` URLs.

## Amendment — 2026-12-05: the conversion, as made

Every product is converted, one commit each, consumers first. What the verification of each step
showed, and what was decided then:

- **The hosts are not all unchanged.** A product that was a plain flake (yagura, hanko, shiori,
  kanna) now exposes its modules through flake-parts, which wraps each in one more `import`: the
  order of the same-priority list definitions it contributes moves (its package in
  `environment.systemPackages`, in `home-manager-path`), so the drvPaths of the hosts that use it
  change once. The derivations are the same; the order in a list is not. Accepted as equivalent.
- **The outputs follow the root's `systems`.** A product that exposed outputs on a system the root
  does not build loses them there: shiori's on `x86_64-darwin`.
- **No formatter app.** The apps `<p>-fmt` are removed for every product: dandori formats the
  products it covers, and will format the others. The checks `<p>-treefmt` that existed stay
  (azukari, kajiba), built by the product's module with `treefmt-nix.lib.evalModule` until dandori
  covers them.
- **Options the root declares.** flake-parts declares `flake.nixosModules` but neither
  `flake.darwinModules`, `flake.homeModules` nor `flake.lib`: the root `flake.nix` declares them,
  the first two as `lazyAttrsOf deferredModule` with the class set, so that the products'
  definitions merge.
- **Not evaluated.** jiban (darwin) and ishizue (aarch64-linux) cannot be evaluated on the machine
  that made the conversion: their derivations, in particular the nix-darwin and home-manager
  modules, are unverified by it.
