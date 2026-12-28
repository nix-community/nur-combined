{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  aws-lc,
  gtk4,
  glib,
  cairo,
  pango,
  gdk-pixbuf,
  graphene,
  libxkbcommon,
  nix-update-script,
}:

rustPlatform.buildRustPackage {
  pname = "airgorah";
  version = "0.9.0-unstable-2026-12-27";

  src = fetchFromGitHub {
    owner = "martin-olivier";
    repo = "airgorah";
    rev = "000f3a2bde40560183219a4fe5388235333ace5b";
    hash = "sha256-ADw3RYWvnmCE+c0EX01/1eUiKrYbCD34cv0JTJJuonU=";
  };

  cargoHash = "sha256-vykf7F0cWUIEBMFw495H/t0qHiBmtl+moY8wTV8q2+A=";

  nativeBuildInputs = [
    pkg-config
  ];
  buildInputs = [
    aws-lc
    gtk4
    glib
    cairo
    pango
    gdk-pixbuf
    graphene
    libxkbcommon
  ];

  env.AWS_LC_SYS_USE_SYSTEM = true;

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

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "WiFi security auditing software";
    homepage = "https://github.com/martin-olivier/airgorah";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "airgorah";
  };
}
