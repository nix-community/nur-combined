{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  wrapGAppsHook4,
  gtk4,
  libadwaita,
  gtk4-layer-shell,
}:

rustPlatform.buildRustPackage rec {
  pname = "waygreet";
  # Matches the Fedora COPR package (waygreet.spec 0.1.0-3).
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "waygreet";
    rev = "71f34f54051ba985075598ac6ae384864062a198";
    hash = "sha256-1LIlu/rL46NIupPTLY+7OMzr4l+/71KWyQgHbIOpNTw=";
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
    gtk4-layer-shell
  ];

  # Same layout as the RPM: stylesheets and example configs under
  # share/waygreet, plus the waygreet-orca user unit. The greetd
  # configuration that launches waygreet (and /etc/greetd/
  # waygreet.toml) is the consumer's job - see nix-config's
  # common/desktop/wm.nix.
  postInstall = ''
    install -Dm644 data/waygreet.css $out/share/waygreet/waygreet.css
    install -Dm644 data/waygreet-high-contrast.css $out/share/waygreet/waygreet-high-contrast.css
    install -Dm644 data/waygreet.toml.example $out/share/waygreet/waygreet.toml.example
    install -Dm644 contrib/greetd-config.toml.example $out/share/waygreet/greetd-config.toml.example
    install -Dm644 systemd/waygreet-orca.service $out/lib/systemd/user/waygreet-orca.service
  '';

  meta = with lib; {
    description = "Accessibility-first Wayland GTK greeter for greetd";
    homepage = "https://github.com/Boo15mario/waygreet";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "waygreet";
  };
}
