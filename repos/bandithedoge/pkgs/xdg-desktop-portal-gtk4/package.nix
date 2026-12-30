{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,

  gtk4,
  pkg-config,
  wrapGAppsHook4,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "xdg-desktop-portal-gtk4";
  version = "1.7.2";
  src = fetchFromGitHub {
    owner = "JohnRTitor";
    repo = "xdg-desktop-portal-gtk4";
    rev = "v${finalAttrs.version}";
    hash = "sha256-8RtRBjtHSS8K+A7QZJkl5u0II4dpvsov1se5BAu1toE=";
  };

  cargoHash = "sha256-jEgAN2HwNW91gcMQ2/fEmOMWNkdcUO5/HnS5WvW6ePI=";

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
  ];

  buildInputs = [ gtk4 ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "GTK4 implementation of xdg-desktop-portal in Rust";
    homepage = "https://github.com/JohnRTitor/xdg-desktop-portal-gtk4";
    license = lib.licenses.lgpl21Plus;
    platforms = lib.platforms.linux;
    mainProgram = "xdg-desktop-portal-gtk4";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
