{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
  protobuf,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "helium-gateway-rs";
  version = "1.3.0-unstable-2026-11-30";
  src = fetchFromGitHub {
    owner = "helium";
    repo = "gateway-rs";
    rev = "69269e31b2605768db92854b3de81e16ae779b82";
    hash = "sha256-S9gqsoevfTpROaizAibOMCfecrjHaNQgkusnobyK61U=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  env.PROTOC = "${protobuf}/bin/protoc";

  cargoHash = "sha256-CvjbgGfphDk61BnKkKWOUXL8pbofz/EDsABaW+QUWec=";

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    mainProgram = "helium_gateway";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Helium Gateway";
    homepage = "https://github.com/helium/gateway-rs";
    license = lib.licenses.asl20;
  };
})
