{
  lib,
  stdenv,
  fetchurl,
  pkg-config,
  wrapGAppsHook3,
  copyDesktopItems,
  makeDesktopItem,
  gtk3,
  webkitgtk_4_1,
  libayatana-appindicator,
  glib-networking,
  coreutils,
  gnused,
  systemd,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "dsh-gtk";
  version = "0.1.4";

  src = fetchurl {
    url = "https://github.com/abcabc0330/dsh-gtk/archive/v${finalAttrs.version}.tar.gz";
    hash = "sha256-HJ9jmIUVQz3JUY7IMMWWKEksNK/yJojrJXUJ6XF54nU=";
  };

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook3
    copyDesktopItems
  ];
  buildInputs = [
    gtk3
    webkitgtk_4_1
    libayatana-appindicator
    glib-networking
  ];

  patches = [ ./local-session.patch ];

  buildPhase = ''
    runHook preBuild
    $CC -DDSH_GTK_VERSION='"${finalAttrs.version}"' -o dsh-gtk dsh-gtk.c \
      $(pkg-config --cflags --libs gtk+-3.0 webkit2gtk-4.1 ayatana-appindicator3-0.1)
    runHook postBuild
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "dsh-gtk";
      desktopName = "DSH GTK";
      comment = "Open an existing DeepSeek Harness web session";
      exec = "dsh-gtk";
      icon = "dsh-gtk";
      categories = [ "Development" ];
    })
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 dsh-gtk "$out/bin/dsh-gtk"
    install -Dm644 dsh-tray.png "$out/share/dsh-gtk/dsh-tray.png"
    install -Dm644 dsh-tray.png "$out/share/icons/hicolor/192x192/apps/dsh-gtk.png"
    install -Dm644 LICENSE "$out/share/licenses/dsh-gtk/LICENSE"
    runHook postInstall
  '';

  # The frontend connects to an existing dsh web instance. It never starts one.
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${lib.makeBinPath [
        coreutils
        gnused
        systemd
      ]}
    )
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/dsh-gtk" --version | grep -Fx "dsh-gtk ${finalAttrs.version}"
    "$out/bin/dsh-gtk" --help | grep -F -- '--toggle'
    unset DISPLAY WAYLAND_DISPLAY
    if "$out/bin/dsh-gtk" 2> "$TMPDIR/headless.log"; then
      echo "unexpected headless startup" >&2
      exit 1
    fi
    grep -F 'dsh-gtk: cannot open display' "$TMPDIR/headless.log"
    runHook postInstallCheck
  '';

  meta = {
    description = "GTK 3 and WebKitGTK tray frontend for DeepSeek Harness";
    homepage = "https://github.com/abcabc0330/dsh-gtk";
    license = lib.licenses.mit;
    mainProgram = "dsh-gtk";
    platforms = [ "x86_64-linux" ];
  };
})
