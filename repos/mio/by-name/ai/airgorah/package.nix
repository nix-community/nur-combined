{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  gtk4,
  glib,
  cairo,
  pango,
  gdk-pixbuf,
  graphene,
  libxkbcommon,
}:

rustPlatform.buildRustPackage {
  pname = "airgorah";
  version = "0.9.0";

  src = fetchFromGitHub {
    owner = "martin-olivier";
    repo = "airgorah";
    rev = "beb5b57a411d4de73cb126afbd7629b765b2cfdf";
    hash = "sha256-+1DRjWux/eXuh52RZy7YIVoLlrck6cFK5catBLtxFNw=";
  };

  cargoHash = "sha256-6X8PpN1PkXU+F7X11wd1JmK3zVm4dBkipxYRqK6H9GM=";

  nativeBuildInputs = [
    pkg-config
  ];
  buildInputs = [
    gtk4
    glib
    cairo
    pango
    gdk-pixbuf
    graphene
    libxkbcommon
  ];

  buildAndTestSubdir = ".";

  postInstall = ''
    install -Dm644 package/.desktop $out/share/applications/airgorah.desktop
    substituteInPlace $out/share/applications/airgorah.desktop \
      --replace-fail 'Icon=/usr/share/pixmaps/airgorah.png' 'Icon=airgorah'
    install -Dm644 crates/gui/icons/app_icon.png $out/share/icons/hicolor/256x256/apps/airgorah.png
    install -Dm644 package/.policy $out/share/polkit-1/actions/org.freedesktop.policykit.exec.airgorah-agent.policy
    substituteInPlace $out/share/polkit-1/actions/org.freedesktop.policykit.exec.airgorah-agent.policy \
      --replace-fail /usr/bin/airgorah-agent $out/bin/airgorah-agent
  '';

  meta = {
    description = "WiFi security auditing software";
    homepage = "https://github.com/martin-olivier/airgorah";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "airgorah";
  };
}
