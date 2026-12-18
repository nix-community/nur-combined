{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  gettext,
  makeWrapper,
  wrapGAppsHook4,
  gobject-introspection,
  glib,
  gtk4,
  libadwaita,
  libnotify,
  hwdata,
  libslimbook,
  python-slimbook,
  slimbook-controlpanel,
  nix-update-script,
}:

let
  pythonEnv = python3.withPackages (ps: [
    python-slimbook
    ps.pygobject3
    ps.dbus-python
    ps.pyzmq
    ps.evdev
    ps.pyudev
    ps.feedparser
    ps.python-dateutil
    ps.requests
  ]);
in
stdenv.mkDerivation {
  pname = "slimbook-service";
  version = "1.0.16-unstable-2026-12-10";

  src = fetchFromGitHub {
    owner = "Slimbook-Team";
    repo = "slimbook_service";
    rev = "147b56644be5f69cb4696da829b6b3b3dbff58ae";
    hash = "sha256-GFhw3E1CsBE0neI2S7hzsiEyzvZTymcZGba3k+vCG7Q=";
  };

  nativeBuildInputs = [
    gettext
    makeWrapper
    wrapGAppsHook4
    gobject-introspection
  ];

  buildInputs = [
    glib
    gtk4
    libadwaita
    libnotify
  ];

  postPatch = ''
    pushd slimbook/usr/share/slimbook >/dev/null

    substituteInPlace common.py \
      --replace-fail "/usr/share/slimbook" "$out/share/slimbook" \
      --replace-fail "/usr/bin/slimbook-controlpanel" "${lib.getExe slimbook-controlpanel}" \
      --replace-fail "/usr/share/misc/pci.ids" "${hwdata}/share/hwdata/pci.ids" \
      --replace-fail "/usr/lib/os-release" "/etc/os-release"

    # Power profile tools belong to the system configuration: look them up
    # there (the code checks that they exist before calling them)
    substituteInPlace event-notify.py \
      --replace-fail "/usr/bin/powerprofilesctl" "/run/current-system/sw/bin/powerprofilesctl" \
      --replace-fail "/usr/bin/tuned-adm" "/run/current-system/sw/bin/tuned-adm"

    # Bare command names, so that the copy the client puts in
    # ~/.config/autostart keeps working across updates
    substituteInPlace slimbook-indicator.desktop \
      --replace-fail "/usr/bin/python3 /usr/share/slimbook/client.py" "slimbookindicator"
    substituteInPlace slimbook-client-autostart.desktop \
      --replace-fail "/usr/bin/slimbookindicator" "slimbookindicator"

    popd >/dev/null
  '';

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    cp -r slimbook/usr/share $out/
    rm $out/share/slimbook/slimbook-indicator.desktop
    install -Dm644 slimbook/usr/share/slimbook/slimbook-indicator.desktop \
      -t $out/share/applications

    # Upstream ships only the .po sources
    for po in $out/share/slimbook/locale-langpack/*/LC_MESSAGES/slimbook.po; do
      msgfmt -o "''${po%.po}.mo" "$po"
      rm "$po"
    done

    install -Dm644 slimbook-service.service -t $out/lib/systemd/system
    substituteInPlace $out/lib/systemd/system/slimbook-service.service \
      --replace-fail "/usr/bin/python3 /usr/share/slimbook/event-notify.py" "$out/bin/slimbook-service"

    runHook postInstall
  '';

  # Wrap by hand: the entry points are scripts in share/, not bin/. Not with
  # the binary wrapper wrapGAppsHook4 brings in: it passes its own path as
  # argv[0], so the Python env no longer finds its site-packages.
  dontWrapGApps = true;
  postFixup = ''
    makeShellWrapper ${pythonEnv.interpreter} $out/bin/slimbookindicator \
      --add-flags $out/share/slimbook/client.py \
      --prefix PATH : ${lib.makeBinPath [ libslimbook ]} \
      "''${gappsWrapperArgs[@]}"

    makeShellWrapper ${pythonEnv.interpreter} $out/bin/slimbook-service \
      --add-flags $out/share/slimbook/event-notify.py \
      --prefix PATH : ${lib.makeBinPath [ libslimbook ]} \
      "''${gappsWrapperArgs[@]}"
  '';

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Slimbook daemon for hotkey/touchpad events and notifications, plus its tray indicator";
    homepage = "https://github.com/Slimbook-Team/slimbook_service";
    license = lib.licenses.gpl3Plus;
    mainProgram = "slimbookindicator";
    platforms = lib.platforms.linux;
  };
}
