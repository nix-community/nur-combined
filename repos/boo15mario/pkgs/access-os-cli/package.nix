{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  python3,
  gtk4,
  gdk-pixbuf,
  pango,
  harfbuzz,
  graphene,
  speechd,
  pipewire,
  pulseaudio,
  sox,
  alsa-utils,
  systemd,
  waylock,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);
  giTypelibPath = lib.makeSearchPath "lib/girepository-1.0" [
    gtk4
    gdk-pixbuf
    pango
    harfbuzz
    graphene
  ];
in
stdenv.mkDerivation rec {
  pname = "access-os-cli";
  # The CLI ships with access-os-config-wm (0.1.0, config
  # Release 12 - the rev nix-config's access-os-config flake input
  # is pinned to, so the CLI's bundled share trees and the WM
  # module's seeded tree are the same source).
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-os-config";
    rev = "4ad364061e162020d4d5e12c94babbbcdeb5ccc5";
    hash = "sha256-iVFQ8ru+Pmh42gppsofmmx49ulQ6BgbdRI8y6MEIqjU=";
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -d $out/bin $out/libexec $out/share/access-os $out/share/sounds
    install -m755 wm/usr/bin/access-os $out/bin/access-os
    install -m755 wm/usr/libexec/access-os-hotkeys $out/libexec/access-os-hotkeys
    install -m755 wm/usr/libexec/access-os-logoff $out/libexec/access-os-logoff
    install -m755 wm/usr/libexec/access-os-wm-migrate $out/libexec/access-os-wm-migrate
    # Helper the log-off action (and the greeter wrapper on the
    # RPM images) plays session sounds through.
    install -m755 wm/usr/libexec/access-os-sound-play $out/libexec/access-os-sound-play
    # Hyprland tray client supervisor (Release 12): the
    # Hyprland autostart and migration 2026122903 reference
    # /usr/libexec/access-os-waytray-supervise; the rewrite
    # below points both at this copy.
    install -m755 wm-hyprland/usr/libexec/access-os-waytray-supervise $out/libexec/access-os-waytray-supervise
    cp -r wm/usr/share/access-os/wm $out/share/access-os/wm
    cp -r wm-hyprland/usr/share/access-os/wm-hyprland $out/share/access-os/wm-hyprland
    cp -r wm/usr/share/sounds/access-os $out/share/sounds/access-os
    chmod -R u+w $out/share

    # The shipped Hyprland bindings and the MiracleWM config call
    # access-os-hotkeys and access-os-logoff by bare name; the RPM
    # keeps them in libexec only, so add bin entry points or the
    # keys would resolve nowhere on NixOS.
    ln -s ../libexec/access-os-hotkeys $out/bin/access-os-hotkeys
    ln -s ../libexec/access-os-logoff $out/bin/access-os-logoff

    # The scripts, and the migration scripts in the share trees,
    # hardcode the FHS locations of the share trees, the libexec
    # helpers and the session sounds; rewrite them to this
    # package's store paths. The file list is explicit - it is
    # exactly the set a grep for the three FHS paths matched in
    # this package's installed tree - so a future file that gains
    # an FHS path cannot slip through unrewritten; it has to be
    # added here. (A listed file that disappears fails the build
    # in substituteInPlace rather than being skipped silently.)
    for f in \
      bin/access-os \
      libexec/access-os-hotkeys \
      libexec/access-os-logoff \
      libexec/access-os-sound-play \
      libexec/access-os-wm-migrate \
      share/access-os/wm/README.md \
      share/access-os/wm/defaults/miracle-wm/config.yaml \
      share/access-os/wm/migrations/2026122601-upgrade-legacy-default.sh \
      share/access-os/wm/migrations/2026122801-ocean-sound-theme.sh \
      share/access-os/wm/migrations/README.md \
      share/access-os/wm-hyprland/defaults/hypr/accessos/autostart.lua \
      share/access-os/wm-hyprland/migrations/2026122701-fix-panel-bindings.sh \
      share/access-os/wm-hyprland/migrations/2026122801-ocean-sound-theme.sh \
      share/access-os/wm-hyprland/migrations/2026122902-fix-autostart-login-sound.sh \
      share/access-os/wm-hyprland/migrations/2026122903-fix-waytray-relaunch.sh \
      share/sounds/access-os/README.md \
    ; do
      substituteInPlace "$out/$f" \
        --replace-warn "/usr/share/access-os" "$out/share/access-os" \
        --replace-warn "/usr/libexec/access-os" "$out/libexec/access-os" \
        --replace-warn "/usr/share/sounds/access-os" "$out/share/sounds/access-os"
    done

    # access-os-hotkeys is a PyGObject GTK4 window.
    substituteInPlace $out/libexec/access-os-hotkeys \
      --replace-fail "#!/usr/bin/python3" "#!${pythonEnv}/bin/python3"

    runHook postInstall
  '';

  postFixup = ''
    # access-os speaks through spd-say, locks through waylock and
    # holds the stay-awake inhibition through systemd-inhibit.
    wrapProgram $out/bin/access-os \
      --prefix PATH : ${
        lib.makeBinPath [
          speechd
          waylock
          systemd
        ]
      }
    wrapProgram $out/libexec/access-os-hotkeys \
      --prefix GI_TYPELIB_PATH : "${giTypelibPath}"
    # The sound helper tries pw-play, paplay, sox play and aplay.
    wrapProgram $out/libexec/access-os-sound-play \
      --prefix PATH : ${
        lib.makeBinPath [
          pipewire
          pulseaudio
          sox
          alsa-utils
        ]
      }
  '';

  meta = with lib; {
    description = "Access OS WM edition command namespace (access-os CLI, hotkey reference, log-off and config migration runner)";
    homepage = "https://github.com/Boo15mario/access-os-config";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "access-os";
  };
}
