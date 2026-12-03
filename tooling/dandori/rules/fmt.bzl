"""Format lints: `<name>-fmt` checks a target's files with the formatter of each language."""

load("//dandori/rules:sh.bzl", "sh_test")

# Per extension: the nixpkgs package and the check, over the tree's files of that extension.
# rustfmt's style edition is treefmt-nix's default, which the products' treefmt used.
_FORMATTERS = {
    ".go": ("go", "out=$(find . -name '*.go' -print0 | xargs -0 gofmt -l); [ -z \"$out\" ] || { echo \"not gofmt-ed: $out\"; exit 1; }"),
    ".nix": ("nixfmt", "find . -name '*.nix' -print0 | xargs -0 nixfmt --check"),
    ".rs": ("rustfmt", "find . -name '*.rs' -print0 | xargs -0 rustfmt --check --edition 2024"),
}

def fmt(name, srcs, deps = [], visibility = None):
    """Makes `<name>-fmt` when srcs hold files of a known language; `dandori test` runs it.

    deps: the target's; only its `files` deps reach the tree (a #[path] module, an imported
    NixOS module), and are checked as well.
    """
    tools = []
    commands = []
    for ext, formatter in sorted(_FORMATTERS.items()):
        if [s for s in srcs if s.endswith(ext)]:
            tools.append(formatter[0])
            commands.append(formatter[1])
    if commands:
        sh_test(
            name = name + "-fmt",
            srcs = [s for s in srcs if [e for e in _FORMATTERS if s.endswith(e)]],
            # The repository's settings (rustfmt.toml), found by walking up from each file.
            deps = deps + ["//:lint-config"],
            command = "\n".join(commands),
            tools = tools,
            visibility = visibility,
        )
