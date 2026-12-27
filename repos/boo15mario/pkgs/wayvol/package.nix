{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  wrapGAppsHook4,
  gtk4,
  libadwaita,
  pipewire,
  wireplumber,
}:

rustPlatform.buildRustPackage rec {
  pname = "wayvol";
  # Matches the Fedora COPR package (wayvol.spec 0.1.1-2).
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "wayvol";
    rev = "d1eded638516041ffaf78943111649dba0093ef7";
    hash = "sha256-Qk9MYruIqZfOpmTSxatqzLi18Qn/V4NJmaMtiQyWwZU=";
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

  buildInputs = [
    gtk4
    libadwaita
  ];

  # wayvol drives PipeWire through wpctl and pw-dump at runtime
  # (the RPM declares Requires: wireplumber); put both on its PATH.
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [ pipewire wireplumber ]}
    )
  '';

  meta = with lib; {
    description = "Accessible GTK4 PipeWire volume mixer for Wayland";
    homepage = "https://github.com/Boo15mario/wayvol";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "wayvol";
  };
}
