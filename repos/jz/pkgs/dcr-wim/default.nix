{
  lib,
  rustc,
  rustPlatform,
  rustPackages_1_100 ? null,
  fetchFromGitHub,
  versionCheckHook,
  nix-update-script,
}:

let
  effectiveRustPlatform =
    if lib.versionAtLeast rustc.version "1.100.0" then
      rustPlatform
    else if rustPackages_1_100 != null then
      rustPackages_1_100.rustPlatform
    else
      rustPlatform;
in
effectiveRustPlatform.buildRustPackage (finalAttrs: {
  pname = "dcr-wim";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "jzbz";
    repo = "dcr-wim";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZDPOWbtKmGifr34EfYUAloZW/n19jMVqhs2saqtZLpc=";
  };

  cargoHash = "sha256-lbeuzobDB3uHz/wPS8kB1KKw7S7zBw7GdMwJ/d9QKk0=";

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Decred — Was It Mixed: lightweight SPV compliance CLI for detecting StakeShuffle CoinJoin deposits";
    homepage = "https://github.com/jzbz/dcr-wim";
    changelog = "https://github.com/jzbz/dcr-wim/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.isc;
    mainProgram = "dcr-wim";
    platforms = lib.platforms.unix;
  };
})
