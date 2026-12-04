# Valid fixtures satisfy schema/log-v1.json; invalid ones whose rule the schema can express
# (missing or reserved field, err outside warn/error) do not. jsonschema-cli (draft 2020-12)
# checks each fixture's input against the schema's entry for its kind.
{ pkgs, lib }:
pkgs.runCommand "nisshi-schema"
  {
    nativeBuildInputs = [
      pkgs.jq
      pkgs.jsonschema-cli
    ];
  }
  ''
    schema=${../../schema/log-v1.json}
    fixtures=${../../fixtures/logs}
    check() { # <fixtures file> <$defs entry>
      jq --arg ref "#/\$defs/$2" '{"$ref": $ref, "$defs": .["$defs"]}' $schema > entry.json
      i=0
      while IFS= read -r line; do
        i=$((i + 1))
        if jq -e 'has("input") and .valid' <<<"$line" >/dev/null; then
          expect=valid
        elif jq -e 'has("input") and (.reason | startswith("missing-field:")
            or startswith("reserved-field:") or startswith("err-format"))' <<<"$line" >/dev/null; then
          expect=invalid
        else
          continue
        fi
        # What a strict parser refuses but the schema only types (strings, numbers): lone UTF-16
        # surrogate escapes become U+FFFD, numbers past a double (1e10000, 400 digits) become 1e308.
        jq -r .input <<<"$line" \
          | sed -E 's/\\u[dD][89a-fA-F][0-9a-fA-F]{2}/\\uFFFD/g; s/([0-9])[eE]\+?[0-9]{4,}/\1e308/g; s/[0-9]{309,}/1e308/g' \
          > instance.json
        if jsonschema-cli validate -d 2020 entry.json -i instance.json > out 2>&1; then
          [ $expect = valid ] || { echo "$1:$i: schema accepts $(jq -r .reason <<<"$line")"; exit 1; }
        else
          [ $expect = invalid ] || { echo "$1:$i: valid fixture rejected by the schema"; cat out; exit 1; }
        fi
      done < $fixtures/$1.ndjson
    }
    check service-lines serviceLine
    check records record
    touch $out
  ''
