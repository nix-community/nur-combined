{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hack3ric-flow";
  version = "0.3.0-unstable-2026-12-17";
  src = fetchFromGitHub {
    owner = "hack3ric";
    repo = "flow";
    rev = "293e63e33283db78fc188eceafb2963759dab5b5";
    hash = "sha256-t/vomgyIor7VmDi1cfCg0Norm5czWstnoD3/oO++JsY=";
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
