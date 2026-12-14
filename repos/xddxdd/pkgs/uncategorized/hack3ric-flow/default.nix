{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hack3ric-flow";
  version = "0.2.0-unstable-2026-12-13";
  src = fetchFromGitHub {
    owner = "hack3ric";
    repo = "flow";
    rev = "a8bf9f3bcc24d880263d9724107067a1c7e42e92";
    hash = "sha256-/Xo+aDkTSc2ITbC5mVWlZde1RGyhRhV95pqV/oiZPSs=";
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
