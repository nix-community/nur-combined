{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hack3ric-flow";
  version = "0.2.0-unstable-2026-12-14";
  src = fetchFromGitHub {
    owner = "hack3ric";
    repo = "flow";
    rev = "92f1b00d0753351ecdab55022d1f9594ff6b7fdc";
    hash = "sha256-518DuyNoh1sieV7WMYnZRrpRykk9O3ZyUVce7gczUf0=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-ZQUMtW/Sf2n6oLdQvVLVsYgH9s9uDxsHe8cLNO1LxvE=";

  # Check requires netlink privileges
  doCheck = false;

  postFixup = ''
    rm -f $out/bin/DONTSHIPIT*
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    changelog = "https://github.com/hack3ric/flow/releases/tag/v${finalAttrs.version}";
    mainProgram = "flow";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "BGP flowspec executor";
    homepage = "https://github.com/hack3ric/flow";
    license = lib.licenses.bsd2;
  };
})
