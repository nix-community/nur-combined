{
  fetchFromGitHub,
  fetchPnpmDeps,
  equicord,
  pnpm_11,
  ...
}: let
  version = "2026-12-02";

  src = fetchFromGitHub {
    owner = "Equicord";
    repo = "Equicord";
    tag = version;
    hash = "sha256-F9UJwnQ2kKZGDgaIYYpbJyiTdBUzrrnUaQa1nDfzFPc=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (equicord) pname;
    inherit version src;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-jxkWfcF9gWXD8PzLXq2O5bmHQUi99AB0f99IP3WktYU=";
  };
in
  equicord.overrideAttrs (old: {
    inherit version src pnpmDeps;

    nativeBuildInputs = map (input:
      if builtins.isAttrs input && builtins.match "pnpm(_[0-9]+)?" (input.pname or "") != null
      then pnpm_11
      else input)
    (old.nativeBuildInputs or []);

    env =
      old.env
      // {
        EQUICORD_HASH = src.tag;
      };

    passthru =
      (old.passthru or {})
      // {
        inherit pnpmDeps;
      };
  })
