{
  lib,
  rustPlatform,
  fetchFromGitLab,
  pkg-config,
  libcec,
  udev,
  wayland,
  zstd,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cec-sync";
  version = "0.3.0-unstable-2026-12-05";

  src = fetchFromGitLab {
    owner = "kira-bruneau";
    repo = "cec-sync";
    rev = "4dfd8cb072323cced9cdf99a3c077ac6d506d895";
    hash = "sha256-f3JTjnEFzKjYPnFXTYI3hGZ889uWz8H7bry8vh9/Alo=";
  };

  cargoHash = "sha256-eazfIiQN68sWN0F6xxurJKhVpbo8iJlGNs0dfxHl5+c=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    libcec
    udev
    wayland
    zstd
  ];

  env.C_INCLUDE_PATH = "${libcec.dev}/include/libcec";

  # No tests
  doCheck = false;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Service for integrating Linux devices into a home theatre system over HDMI-CEC";
    homepage = "https://gitlab.com/kira-bruneau/cec-sync";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ kira-bruneau ];
    platforms = lib.platforms.linux;
    mainProgram = "cec-sync";
  };
})
