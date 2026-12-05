# nuri

塗り, the finishing coat: the colour palette applied last, over every tool.

**Yukiyo** (雪夜, a snowy night) is a dark palette in the discipline of Nord, with more contrast. Its 24
colours are not picked by hand: they come from seven OKLCH parameters in `yukiyo.json`. Neutrals
share one hue and chroma; every accent shares one lightness and one chroma, only the hue changes.

| File | Role |
|---|---|
| `yukiyo.json` | the parameters, the only thing to edit |
| `generate.nim` | the generator: parameters in, base24 YAML out, WCAG contrasts on stderr |
| `yukiyo.yaml` | the generated scheme ([Tinted Theming](https://github.com/tinted-theming/home) base24), committed |

Change a parameter, then regenerate with `nix run ..#nuri` (from `nuri/`) and commit both files. The
`nuri-yukiyo` check of the monorepo's root flake fails if
`yukiyo.yaml` no longer matches `yukiyo.json`.

The monorepo's root flake exposes the scheme as `lib.nuri.schemes.yukiyo`, for Stylix (`stylix.base16Scheme`) or any base16/base24
consumer. The slots keep their ANSI meaning (`base08` is red, `base0D` blue…); the roles in source code
(keywords in frost blue, strings in green…) follow Nord's split.
