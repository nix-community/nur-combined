{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hack3ric-flow";
  version = "0.3.0-unstable-2026-12-22";
  src = fetchFromGitHub {
    owner = "hack3ric";
    repo = "flow";
    rev = "c74064259d6df49a2067a1636809276e116599d3";
    hash = "sha256-Rif4/Xnn0Z2OKQB1Sq6LPxdc3Uo8bKqgIXglKiqUq78=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-DfzjR2QQEvPdsXj3vfaTToIFKYhxZ/wyZNal1R/wXaU=";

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
