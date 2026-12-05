{
  lib,
  dbus,
  desktop-file-utils,
  fetchFromGitHub,
  gettext,
  glib,
  gtk4,
  gtk4-layer-shell,
  json-glib,
  libevdev,
  libinput,
  ncurses,
  nix-update-script,
  pkg-config,
  stdenv,
  systemd,
  versionCheckHook,
  wayland,
  wayland-scanner,
  wrapGAppsHook4,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "seekey";
  version = "0.3.3";

  src = fetchFromGitHub {
    owner = "Nakanomk";
    repo = "Seekey";
    tag = "v${finalAttrs.version}";
    hash = "sha256-8oYsoFYDkWx8+qGVK0UrU/1IprsyOUpk4NwaOwu9CDc=";
  };

  makeFlags = [ "PREFIX=$(out)" ];

  nativeBuildInputs = [
    gettext
    glib
    pkg-config
    wayland-scanner
    wrapGAppsHook4
  ];

  buildInputs = [
    gtk4
    gtk4-layer-shell
    json-glib
    libevdev
    libinput
    ncurses
    systemd
    wayland
  ];

  nativeCheckInputs = [
    dbus
    desktop-file-utils
  ];
  # 0.3.3 tests open X11 windows and match /proc/locks device numbers,
  # which do not hold inside Nix builds.
  doCheck = false;

  postInstall = ''
    install -Dm644 /dev/stdin "$out/lib/udev/rules.d/99-seekey.rules" <<'EOF'
    # Seekey: allow members of the input group to access input event devices.
    KERNEL=="event*", SUBSYSTEM=="input", GROUP="input", MODE="0660"
    EOF
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Wayland keyboard visualizer with floating key bubbles";
    homepage = "https://github.com/Nakanomk/Seekey";
    changelog = "https://github.com/Nakanomk/Seekey/compare/v0.2.1...v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "seekey";
    platforms = lib.platforms.linux;
  };
})
