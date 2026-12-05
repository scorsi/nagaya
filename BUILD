load("//tooling/dandori/rules:files.bzl", "files")

# The repository's format and lint settings, shared by every product: each fmt and lint target
# depends on them (dandori/rules), and editors read the same files. rustfmt finds rustfmt.toml by
# walking up from a file, clippy reads clippy.toml, LuaLS .luarc.json.
files(
    name = "lint-config",
    srcs = [".luarc.json"] + glob([
        "clippy.toml",
        "rustfmt.toml",
    ]),
    visibility = ["public"],
)
