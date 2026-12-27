{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  wrapGAppsHook4,
  gtk4,
  wayland,
}:

rustPlatform.buildRustPackage rec {
  pname = "wayclip";
  # Matches the Fedora COPR package (wayclip.spec 0.1.1-2) and the
  # workspace version in Cargo.toml.
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "wayclip";
    rev = "605dafa630a539dbdeeca2eead895232b268d44a";
    hash = "sha256-hgxeDNhquyKxh4vkueohC5drMiT+IZ3IZeF//SZ1dXU=";
  };

  cargoLock = {
    lockFile = ./Cargo.lock;
  };

  postPatch = ''
    cp ${./Cargo.lock} Cargo.lock
  '';

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
  ];

  # gtk4 for the client; wayland for the daemon's wayland-client
  # (ext-data-control clipboard watcher).
  buildInputs = [
    gtk4
    wayland
  ];

  meta = with lib; {
    description = "Clipboard history manager for Wayland (daemon + GTK4 client)";
    homepage = "https://github.com/Boo15mario/wayclip";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayclip";
  };
}
