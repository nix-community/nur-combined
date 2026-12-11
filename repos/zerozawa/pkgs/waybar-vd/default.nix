{
  fetchFromGitHub,
  lib,
  rustPlatform,
  glib,
  pango,
  cairo,
  gdk-pixbuf,
  gtk3,
  pkg-config,
}:
rustPlatform.buildRustPackage rec {
  pname = "waybar-vd";
  version = "0.1.2";
  cargoLock.lockFile = ./Cargo.lock;
  postPatch = ''
    ln -s ${./Cargo.lock} Cargo.lock
  '';

  src = fetchFromGitHub {
    owner = "givani30";
    repo = pname;
    rev = "v${version}";
    hash = "sha256-5TeW3FJGtAp8foeX9LIT0lpgroK3YOOCJRIisSmj+/I=";
  };

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    glib
    pango
    cairo
    gdk-pixbuf
    gtk3
  ];

  meta = with lib; {
    description = "A high-performance CFFI module for Waybar that displays Hyprland virtual desktops with real-time updates and click handling.";
    homepage = "https://github.com/givani30/waybar-vd";
    license = with licenses; [ mit ];
    platforms = with platforms; (intersectLists x86_64 linux);
    sourceProvenance = with sourceTypes; [ fromSource ];
  };
}
