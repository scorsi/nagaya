load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:sh.bzl", "sh_test")

files(
    name = "proto",
    srcs = glob(["**/*.proto"]),
)

sh_test(
    name = "buf-lint",
    srcs = ["buf.yaml"],
    command = "cd kekkai/proto && buf lint",
    tools = ["buf"],
    deps = [":proto"],
)
