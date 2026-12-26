{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  makeWrapper,
  wrapGAppsHook4,
  gobject-introspection,
  python3,
  gtk4,
  libadwaita,
  graphene,
  librsvg,
  adwaita-icon-theme,
  gsettings-desktop-schemas,
  bluez,
  pulseaudio,
  fontconfig,
  xdg-utils,
  maintainers,
}:

let
  pythonEnv = python3.withPackages (ps: with ps; [
    pygobject3
    dbus-python
    pycairo
  ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "eara";
  version = "0.7.0";

  src = fetchFromGitHub {
    owner = "oneydef";
    repo = "EarA-linux";
    tag = "v${finalAttrs.version}";
    hash = "sha256-w5Avm77IuujkOTfykBpLvq45QmleoOMRNJQzYsmspl0=";
  };

  nativeBuildInputs = [
    meson
    ninja
    makeWrapper
    wrapGAppsHook4
    gobject-introspection
  ];

  buildInputs = [
    gtk4
    libadwaita
    graphene
    librsvg
    adwaita-icon-theme
    gsettings-desktop-schemas
    pythonEnv
  ];

  postInstall = ''
    # The upstream launcher is meant for the Flatpak layout (/app/share/eara).
    rm "$out/bin/io.github.oneydef.eara"

    makeWrapper "${pythonEnv}/bin/python3" "$out/bin/eara" \
      --prefix PYTHONPATH : "$out/share/eara" \
      --add-flags "-m eara" \
      --prefix PATH : "${lib.makeBinPath [ bluez pulseaudio fontconfig xdg-utils ]}"

    substituteInPlace "$out/share/applications/io.github.oneydef.eara.desktop" \
      --replace-fail "Exec=io.github.oneydef.eara" "Exec=eara gui"
  '';

  meta = with lib; {
    description = "Unofficial GTK4 companion for Nothing and CMF earbuds on Linux";
    homepage = "https://github.com/oneydef/EarA-linux";
    changelog = "https://github.com/oneydef/EarA-linux/releases/tag/v${finalAttrs.version}";
    license = licenses.gpl3Plus;
    sourceProvenance = with sourceTypes; [ fromSource ];
    platforms = platforms.linux;
    mainProgram = "eara";
    maintainers = with maintainers; [ greep ];
  };
})
