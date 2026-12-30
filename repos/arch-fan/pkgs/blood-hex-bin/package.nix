{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  writeShellApplication,
  curl,
  dbus,
  fontconfig,
  freetype,
  harfbuzz,
  jq,
  libnotify,
  libpulseaudio,
  libx11,
  libxcb,
  libxkbcommon,
  libxtst,
  perl,
  pulseaudio,
  vulkan-loader,
  wayland,
  wl-clipboard,
  wtype,
  xclip,
  xdg-utils,
}:

let
  # Upstream serves each release under the hash of its tarball.
  sha256 = "c38a03720a81096b153a9324b1b44f7a81581075fd198679be16546eb4e30a26";

  updateScript = writeShellApplication {
    name = "update-blood-hex-bin";

    runtimeInputs = [
      curl
      jq
      perl
    ];

    text = builtins.readFile ./update.sh;
  };
in
# Upstream's beta binary: there is no Blood compiler in nixpkgs to build it.
stdenv.mkDerivation (finalAttrs: {
  pname = "blood-hex";
  version = "4.0.0-beta.35";

  src = fetchurl {
    url = "https://anoma.ly/release/hex/files/${sha256}/Hex-linux-x64.tar.gz";
    inherit sha256;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [
    fontconfig
    freetype
    harfbuzz
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
    wayland
  ];

  # dlopen()ed: the tray icon, the microphone, the shortcut on X11 and, by the
  # bundled libwgpu_native.so, Vulkan. Not `runtimeDependencies`, which only
  # reaches executables.
  appendRunpaths = [
    (lib.makeLibraryPath [
      dbus
      libpulseaudio
      libx11
      libxtst
      vulkan-loader
    ])
  ];

  dontStrip = true;

  # It finds its resources from its own path, and leaves itself out of the calls
  # it detects by its own name, so the wrapper must not rename it.
  # Left to the user's PATH: playerctl (pausing music while dictating), grim
  # (screenshots) and ydotool.
  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/blood-hex
    cp -r bin lib share $out/libexec/blood-hex/
    install -Dm644 share/blood-hex/icons/ruby.png \
      $out/share/icons/hicolor/512x512/apps/blood-hex.png

    makeWrapper $out/libexec/blood-hex/bin/blood-hex $out/bin/blood-hex \
      --suffix PATH : ${
        lib.makeBinPath [
          curl # model downloads
          libnotify
          pulseaudio # pactl: the list of microphones
          wl-clipboard
          wtype
          xclip
          xdg-utils
        ]
      }

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "blood-hex";
      desktopName = "Blood Hex";
      comment = "Local voice dictation and transcription";
      exec = "blood-hex";
      icon = "blood-hex";
      categories = [
        "Utility"
        "Accessibility"
      ];
      startupNotify = true;
      startupWMClass = "blood-hex";
    })
  ];

  # Not versionCheckHook: `--version` prints 0.1.0 in every beta. Writing a
  # setting loads every linked library and opens its database.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    grep -Fx '${finalAttrs.version}' $out/libexec/blood-hex/share/blood-hex/VERSION
    HOME=$(mktemp -d) $out/bin/blood-hex --setting hotkey custom:F9 | grep -F 'custom:F9'

    runHook postInstallCheck
  '';

  passthru.updateScript = [
    (lib.getExe updateScript)
    "pkgs/blood-hex-bin/package.nix"
  ];

  meta = {
    description = "Local voice dictation: the Hex 4 beta, written in Blood";
    homepage = "https://anoma.ly/hex/blood/";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "blood-hex";
  };
})
