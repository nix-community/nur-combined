{
  lib,
  stdenv,
  rustPlatform,
  nix-update-script,
  sable-next-wasm,
  fetchFromForgejo,
  fetchPnpmDeps,
  pnpm_12,
  pnpmConfigHook,
  nodejs_26,
}:

let
  pnpm = pnpm_12;
  nodejs = nodejs_26;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sable-next-unwrapped";
  version = "26.12.5";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromForgejo {
    domain = "git.sable.moe";
    owner = "SableClient";
    repo = "sable-next";
    tag = "v${finalAttrs.version}";
    hash = "sha256-9qEcsiv+XrFTKssCX/hfrazA+1W+hIyLRD8CZ6NDjag=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) src;
    hash = "sha256-WCjSfskn8LP3HpZlp0SDkk57ZkSu/EPnTt6zgHHULH0=";
  };

  nativeBuildInputs = [
    pnpm
    pnpmConfigHook
    nodejs
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-4DCqAtHwowf7r+Tqllk0ZL59oPEGuTF5+UcA8zM5byA=";
  };

  env = {
    VITE_APP_VERSION = finalAttrs.version;
    VITE_BUILD_HASH = finalAttrs.src.rev;
    SABLE_BUILD_FLAVOR = "stable";
    SABLE_FOSS = 1;
  };

  buildPhase = ''
    runHook preBuild

    mkdir -p src/generated/wasm
    cp -r --no-preserve=mode ${sable-next-wasm}/. src/generated/wasm/

    pnpm exec vite build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    cp -r dist $out

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Sable rewrite in Rust and Svelte. An almost stable Matrix client";
    homepage = "https://git.sable.moe/SableClient/sable-next";
    changelog = "https://git.sable.moe/SableClient/sable-next/src/tag/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ bartoostveen ];
    platforms = lib.platforms.all;
  };
})
