{
  autoPatchelfHook,
  fetchFromGitHub,
  fetchPnpmDeps,
  nodejs-slim,
  stdenvNoCC,
  equicord,
  fetchzip,
  libgcc,
  lib,
  ...
}: let
  version = "2026-12-15";

  src = fetchFromGitHub {
    owner = "Equicord";
    repo = "Equicord";
    tag = version;
    hash = "sha256-dBSvk46GObPtsRsseoXfJOEOr6PFDPdy7Rs2tRpb7Pw=";
  };

  pnpmVersion = "12.28.0";

  pnpmPlatforms = {
    x86_64-linux = {
      asset = "linux-x64";
      hash = "sha256-3csPIV1DL5WhNjTvZaNbsbhsKHPGjW+CwaRDbPZQmXs=";
    };
    aarch64-linux = {
      asset = "linux-arm64";
      hash = "sha256-fKzVWVlIkeWVM3vC0DW5r10PwNt2KRITSfJRMa21qmU=";
    };
    aarch64-darwin = {
      asset = "darwin-arm64";
      hash = "sha256-grL+B58DZMe9j6OqZQcX7Suu8YYWnudCNmLeUz/P+h4=";
    };
  };

  pnpmInfo = pnpmPlatforms.${stdenvNoCC.hostPlatform.system} or (throw "equicord: pnpm ${pnpmVersion} is not available for ${stdenvNoCC.hostPlatform.system}");

  pnpm = stdenvNoCC.mkDerivation {
    name = "pnpm-${pnpmVersion}";
    version = pnpmVersion;

    src = fetchzip {
      url = "https://github.com/pnpm/pnpm/releases/download/v${pnpmVersion}/pnpm-${pnpmInfo.asset}.tar.gz";
      inherit (pnpmInfo) hash;
      stripRoot = false;
    };

    nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [autoPatchelfHook];

    buildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [libgcc];

    dontBuild = true;

    dontStrip = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      cp -a pnpm dist $out/bin/

      runHook postInstall
    '';

    passthru = {inherit nodejs-slim;};
  };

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
