{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "dnsglobe";
  version = "0.5.1";

  src = fetchFromGitHub {
    owner = "514-labs";
    repo = "dnsglobe";
    tag = "v${finalAttrs.version}";
    hash = "sha256-3q8jOBE2Ugf3d+CkwHcAXY6QaykMOGEigoHZRIisAjw=";
  };

  cargoHash = "sha256-j05fe6xduRMikT1rgl1m9JcG/5JddL0JW2NHqiwfWzc=";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Global DNS propagation checker TUI";
    homepage = "https://github.com/514-labs/dnsglobe";
    license = lib.licenses.mit;
    mainProgram = "dnsglobe";
  };
})
