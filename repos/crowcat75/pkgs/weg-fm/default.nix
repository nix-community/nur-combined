{
  lib,
  fetchFromGitHub,
  python3Packages,
  gtk4,
  gdk-pixbuf,
  shared-mime-info,
  gobject-introspection,
  wrapGAppsHook4,
  fd,
  ffmpegthumbnailer,
  dbus,
  xvfb-run,
  desktop-file-utils,
}:

python3Packages.buildPythonApplication {
  pname = "weg-fm";
  version = "1.0.5";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "frsaghna";
    repo = "weg-fm";
    rev = "6e924ba561e21c4809a96a556415c4e728c93db5";
    hash = "sha256-wUokpfHWNLKeaUR2BSCqYv9y9GVr+7/kPEUzR+AfMmM=";
  };

  patches = [ ./three-pane-layout.patch ];

  # The upstream tag tracks generated setuptools output.
  postPatch = ''
    rm -rf build weg_fm.egg-info
  '';

  build-system = [ python3Packages.setuptools ];
  dependencies = [ python3Packages.pygobject3 ];

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsHook4
  ];
  buildInputs = [
    gtk4
    gdk-pixbuf
    shared-mime-info
  ];

  dontWrapGApps = true;
  preFixup = ''
    makeWrapperArgs+=(
      "''${gappsWrapperArgs[@]}"
      --prefix XDG_DATA_DIRS : "${shared-mime-info}/share"
      --prefix PATH : "${
        lib.makeBinPath [
          fd
          ffmpegthumbnailer
        ]
      }"
    )
  '';

  nativeCheckInputs = [
    dbus
    xvfb-run
    desktop-file-utils
    fd
    ffmpegthumbnailer
  ];

  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/weg-home"
    export XDG_DATA_DIRS="${shared-mime-info}/share"
    export XDG_DATA_HOME="$HOME/.local/share"
    export GTK_A11Y=none
    export GDK_BACKEND=x11
    mkdir -p "$HOME/.config/omarchy/current/theme"
    printf 'background = "#1a1b26"\n' > "$HOME/.config/omarchy/current/theme/colors.toml"
    dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf -- xvfb-run -a ${python3Packages.python.interpreter} -m unittest discover -s tests
    desktop-file-validate "$out/share/applications/fm.weg.WegFM.desktop"
    test -f "$out/share/licenses/weg-fm/LICENSE"
    dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf -- xvfb-run -a "$out/bin/weg" --auto-test "$HOME"
    runHook postInstallCheck
  '';

  meta = {
    description = "Keyboard-first GTK4 file manager";
    homepage = "https://github.com/frsaghna/weg-fm";
    license = lib.licenses.gpl3Plus;
    mainProgram = "weg";
    platforms = lib.platforms.linux;
  };
}
