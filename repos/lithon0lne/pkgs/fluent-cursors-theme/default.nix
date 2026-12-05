# Base adwaita-icon-theme
# 2 Name: Fluent-cursors, Fluent-cursors-dark

{
  lib,
  stdenv,
  fetchFromGitHub,
  gtk3,
  nix-update-script,
  pkg-config,
  gdk-pixbuf,
  librsvg,
  hicolor-icon-theme,
}:

stdenv.mkDerivation rec {
  pname = "fluent-cursors-theme";
  version = "2026-07-27";
  src = fetchFromGitHub {
    owner = "vinceliuice";
    repo = "Fluent-icon-theme";
    rev = version;
    hash = "sha256-KtLz5LuaDsaHqFfTUywb9XVOxj3A1tBAsip4OdqX8xk=";
  };

  dontBuild = true;
  nativeBuildInputs = [
    pkg-config
    gtk3
  ];
  buildInputs = [
    gdk-pixbuf
    librsvg
  ];

  propagatedBuildInputs = [
    # For convenience, we can specify adwaita-icon-theme only in packages
    hicolor-icon-theme
  ];
  dontDropIconThemeCache = true;
  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/icons
    cp -r cursors/dist $out/share/icons/Fluent-cursors
    cp -r cursors/dist $out/share/icons/Fluent-cursors-dark

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Fluent cursors theme for linux desktops";
    changelog = "https://github.com/vinceliuice/Fluent-icon-theme/releases/tag/${version}";
    homepage = "https://github.com/vinceliuice/Fluent-icon-theme";
    license = licenses.gpl3Only;
    platforms = platforms.all;
  };
}
