# Valid fixtures satisfy schema/log-v1.json; invalid ones whose rule the schema can express
# (missing or reserved field, err outside warn/error) do not.
{ pkgs, lib }:
pkgs.runCommand "nisshi-schema"
  {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.jsonschema ])) ];
  }
  ''
    python3 - ${../../schema/log-v1.json} ${../../fixtures/logs} <<'EOF'
    import json, sys
    from jsonschema import Draft202012Validator as V
    schema = json.load(open(sys.argv[1]))
    V.check_schema(schema)
    for name, ref in (("service-lines", "#/$defs/serviceLine"), ("records", "#/$defs/record")):
        v = V({"$ref": ref, "$defs": schema["$defs"]})
        for i, line in enumerate(open(f"{sys.argv[2]}/{name}.ndjson"), 1):
            fx = json.loads(line)
            if "input" not in fx:
                continue
            if fx["valid"]:
                errs = list(v.iter_errors(json.loads(fx["input"])))
                assert not errs, f"{name}:{i}: valid fixture rejected by the schema: {errs[0].message}"
            elif fx["reason"].startswith(("missing-field:", "reserved-field:", "err-format")):
                assert not v.is_valid(json.loads(fx["input"])), f"{name}:{i}: schema accepts {fx['reason']}"
    EOF
    touch $out
  ''
