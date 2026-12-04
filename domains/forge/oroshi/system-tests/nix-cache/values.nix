# What the machines and the script share (data.nix gives it to the script).
{ lib }:
{
  # Valid configuration placeholders, replaced with VM-generated credentials.
  templateKey = builtins.readFile ../../oroshi-nix/tests/fixtures/narinfo/test.example.org-1.pub;
  templateHash = builtins.hashString "sha256" "oroshi-test-placeholder";
  # Untrusted until the mixed-closure scenario substitutes the VM upstream key.
  upstreamTemplateKey = lib.fileContents ../../oroshi-nix/tests/fixtures/narinfo/cache.nixos.org-1.pub;
  # Lowered to the stored bytes after the restart to exercise 507.
  templateMaxBytes = 1073741824;
  maxNarBytes = 65536;
  # A known token whose only scope is not nix:write.
  readerToken = "oroshi-test-reader-token";
}
