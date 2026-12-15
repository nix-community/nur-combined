{
  fetchFromGitHub,
  fetchPnpmDeps,
  callPackage,
  equicord,
  path,
  zstd,
  ...
}: let
  version = "2026-12-14";

  src = fetchFromGitHub {
    owner = "Equicord";
    repo = "Equicord";
    tag = version;
    hash = "sha256-7atUv9xLVwEKstT3jKnNgaYGO9Ezd8WUBWnHk7KRIcQ=";
  };

  pnpm =
    (callPackage "${path}/pkgs/development/tools/pnpm/generic-rust.nix" {
      version = "12.28.0";
      srcHash = "sha256-EgKdmqkT0LPXb5rN8NGMTZiWjwNFoT88OBIyYFcVaWU=";
      cargoHash = "sha256-kETnyord1O/8WZS09HP40FamYSJGJxBmY7uGIBfHJaU=";
    })
    .overrideAttrs (old: {
      buildInputs = old.buildInputs ++ [zstd];
    });

  pnpmDeps = fetchPnpmDeps {
    inherit (equicord) pname;
    inherit version src pnpm;
    fetcherVersion = 5;
    hash = "sha256-WZckIKBIhAQTpFTp3lusb/9CWpy1yiA5HEy7QFq11qU=";
  };
in
  equicord.overrideAttrs (old: {
    inherit version src pnpmDeps;

    nativeBuildInputs = map (input:
      if builtins.isAttrs input && builtins.match "pnpm(_[0-9]+)?" (input.pname or "") != null
      then pnpm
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
