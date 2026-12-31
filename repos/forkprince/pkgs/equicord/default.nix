{
  fetchFromGitHub,
  fetchPnpmDeps,
  equicord,
  pnpm_11,
  ...
}: let
  version = "2026-12-15";

  src = fetchFromGitHub {
    owner = "Equicord";
    repo = "Equicord";
    tag = version;
    hash = "sha256-dBSvk46GObPtsRsseoXfJOEOr6PFDPdy7Rs2tRpb7Pw=";
  };

  stripPeerOverrides = ''
    sed -i -E "/^[[:space:]]*(['\"]?)[^:'\"]+:peer\1:/d" pnpm-workspace.yaml pnpm-lock.yaml
  '';

  pnpmDeps = fetchPnpmDeps {
    inherit (equicord) pname;
    inherit version src;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    prePnpmInstall = stripPeerOverrides;
    hash = "sha256-Fn+jx8wTrQVKkYq3wCBSEjst7ghtrkIjkUVJz/pUaiE=";
    env = {
      pnpm_config_block_exotic_subdeps = "false";
    };
  };
in
  equicord.overrideAttrs (old: {
    inherit version src pnpmDeps;

    postPatch = (old.postPatch or "") + stripPeerOverrides;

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
