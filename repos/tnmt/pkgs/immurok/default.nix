{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  glib,
  gtk4,
  libadwaita,
  dbus,
  systemd,
  linux-pam,
  python3,
  wrapGAppsHook4,
  gobject-introspection,
  nix-update-script,
}:

let
  pythonEnv = python3.withPackages (ps: [
    ps.dbus-fast
    ps.pygobject3
  ]);
in
rustPlatform.buildRustPackage rec {
  pname = "immurok";
  version = "0.9.5-beta";

  src = fetchFromGitHub {
    owner = "immurok";
    repo = "app-linux-rs";
    rev = "v${version}";
    hash = "sha256-buFmAEOkUQ8gOHOJwMRnmAAgNamNCX3imtAZwvYiHqs=";
  };

  cargoHash = "sha256-n+nCB1Pux+iQvhalZI31DUH/iedX0fWLWRLCxtzH00w=";

  nativeBuildInputs = [
    pkg-config
    glib
    wrapGAppsHook4
    gobject-introspection
  ];

  buildInputs = [
    gtk4
    libadwaita
    dbus
    systemd
    linux-pam
  ];

  # 上流の単体テストは BLE 実機か稼働中の daemon を前提にするものを含む。
  doCheck = false;

  # ヘルパースクリプトは python3 と gi / dbus-fast を絶対パスで指定する。
  postPatch = ''
    patchShebangs scripts
    substituteInPlace scripts/immurok-auth-dialog scripts/ble-notify-helper.py \
      --replace-quiet '#!/usr/bin/python3' '#!${pythonEnv.interpreter}'
    # daemon は PATH 上の python3 でヘルパーを起動するため、dbus-fast 入りの interpreter を直接指す。
    substituteInPlace crates/immurok-daemon/src/ble.rs \
      --replace-fail 'Command::new("python3")' 'Command::new("${pythonEnv.interpreter}")'
  '';

  postBuild = ''
    make -C pam pam_immurok.so
  '';

  # session-agent は実行ファイルの隣の auth-dialog を、daemon は ../scripts の
  # ble-notify-helper.py を探す。後者は python に渡すだけなので bin に置かず wrap を避ける。
  postInstall = ''
    install -Dm755 scripts/immurok-auth-dialog $out/bin/immurok-auth-dialog
    install -Dm755 scripts/ble-notify-helper.py $out/scripts/ble-notify-helper.py
    install -Dm755 pam/pam_immurok.so $out/lib/security/pam_immurok.so

    install -Dm644 packaging/immurok-daemon.service $out/lib/systemd/system/immurok-daemon.service
    install -Dm644 packaging/immurok-session-agent.service $out/lib/systemd/user/immurok-session-agent.service
    substituteInPlace $out/lib/systemd/system/immurok-daemon.service \
      --replace-fail /usr/bin/immurok-daemon $out/bin/immurok-daemon
    substituteInPlace $out/lib/systemd/user/immurok-session-agent.service \
      --replace-fail /usr/bin/immurok-session-agent $out/bin/immurok-session-agent

    install -Dm644 packaging/dbus/immurok.conf $out/share/dbus-1/system.d/immurok.conf
    install -Dm644 packaging/polkit/49-immurok.rules $out/share/polkit-1/rules.d/49-immurok.rules
    install -Dm644 packaging/com.immurok.Settings.desktop $out/share/applications/com.immurok.Settings.desktop
    install -Dm644 packaging/com.immurok.Settings.service $out/share/dbus-1/services/com.immurok.Settings.service
    substituteInPlace $out/share/dbus-1/services/com.immurok.Settings.service \
      --replace-fail /usr/bin/immurok-gui $out/bin/immurok-gui
    for d in packaging/icons/hicolor/*/apps; do
      size="$(basename "$(dirname "$d")")"
      install -Dm644 "$d/com.immurok.Settings.png" "$out/share/icons/hicolor/$size/apps/com.immurok.Settings.png"
    done
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Companion daemon, PAM module and GTK app for the immurok wireless fingerprint key";
    homepage = "https://immurok.com";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "immurok-cli";
  };
}
