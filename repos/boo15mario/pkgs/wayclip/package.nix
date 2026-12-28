{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  wrapGAppsHook4,
  gtk4,
  wayland,
  sqlite,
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
  # (ext-data-control clipboard watcher); sqlite for the daemon:
  # its rusqlite (libsqlite3-sys) links the system libsqlite3, so
  # without it the daemon fails to link (-lsqlite3) against
  # nix-config's nixpkgs pin.
  buildInputs = [
    gtk4
    wayland
    sqlite
  ];

  meta = with lib; {
    description = "Clipboard history manager for Wayland (daemon + GTK4 client)";
    homepage = "https://github.com/Boo15mario/wayclip";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayclip";
  };
}
