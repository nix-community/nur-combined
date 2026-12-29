{
  lib,
  cairo,
  copyDesktopItems,
  dbus,
  eudev,
  fetchFromGitHub,
  installShellFiles,
  libdisplay-info,
  libgbm,
  libglvnd,
  libinput,
  libxkbcommon,
  pango,
  pipewire,
  pkg-config,
  rustPlatform,
  seatd,
  stdenv,
  systemdLibs,
  wayland,
  withDbus ? true,
  withDinit ? false,
  withLto ? false,
  withNative ? false,
  withScreencastSupport ? true,
  withSystemd ? true,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "niri-git";
  version = "26.12-unstable-2026-12-29";

  src = fetchFromGitHub {
    owner = "niri-wm";
    repo = "niri";
    rev = "916ab0abcf2f5cb1021fd9c8e10689c01908aa54";
    hash = "sha256-wEZbbqNJKD1faBXwjys5UPa6My0rahSmk6VC/nAy2A0=";
  };

  cargoHash = "sha256-GlP/o9r1b2xsgH7Op26+zRV5KLZIFfyKJ64Tbe/GRT0=";

  outputs = [
    "out"
    "doc"
  ];

  postPatch = ''
    patchShebangs resources/niri-session

    substituteInPlace resources/niri.service \
      --replace-fail 'ExecStart=niri' "ExecStart=${placeholder "out"}/bin/niri"
  '';

  strictDeps = true;

  nativeBuildInputs = [
    copyDesktopItems
    installShellFiles
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    cairo
    libdisplay-info
    libgbm
    libglvnd
    libinput
    pango
    seatd
    wayland
    libxkbcommon
  ]
  ++ lib.optional (withDbus || withScreencastSupport || withSystemd) dbus
  ++ lib.optional withScreencastSupport pipewire
  ++ lib.optional withSystemd systemdLibs
  ++ lib.optional (!withSystemd) eudev;

  buildFeatures =
    lib.optional withDbus "dbus"
    ++ lib.optional withDinit "dinit"
    ++ lib.optional withScreencastSupport "xdp-gnome-screencast"
    ++ lib.optional withSystemd "systemd";
  buildNoDefaultFeatures = true;

  # niri runs a compositor instance (mock backend) during tests and creates a socket in runtime dir.
  preCheck = ''
    export XDG_RUNTIME_DIR="$(mktemp -d)"
  '';

  checkFlags = [
    # Requires a valid EGL display, unavailable inside the Nix sandbox.
    "--skip=::egl"
  ];

  postInstall = ''
    install -Dm0644 README.md resources/default-config.kdl -t $doc/share/doc/niri
    if [ -d docs/wiki ]; then
      cp -r docs/wiki $doc/share/doc/niri/wiki
    fi

    install -Dm0644 resources/niri.desktop -t $out/share/wayland-sessions
    install -Dm0644 resources/niri.png -t $out/share/icons/hicolor/256x256/apps
    install -Dm0644 resources/niri.svg -t $out/share/icons/hicolor/scalable/apps
  ''
  + lib.optionalString withDbus ''
    install -Dm0644 resources/niri-portals.conf -t $out/share/xdg-desktop-portal
  ''
  + lib.optionalString (withSystemd || withDinit) ''
    install -Dm0755 resources/niri-session -t $out/bin
  ''
  + lib.optionalString withSystemd ''
    install -Dm0644 resources/niri{.service,-shutdown.target} -t $out/lib/systemd/user
  ''
  + lib.optionalString withDinit ''
    install -Dm0644 resources/dinit/niri{-shutdown,} -t $out/lib/dinit.d/user
  ''
  + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    installShellCompletion --cmd niri \
      --bash <($out/bin/niri completions bash) \
      --fish <($out/bin/niri completions fish) \
      --nushell <($out/bin/niri completions nushell) \
      --zsh <($out/bin/niri completions zsh)
  '';

  desktopItems = [ "${finalAttrs.src}/resources/rs.bxt.niri.desktop" ];

  env = {
    RUSTFLAGS = lib.concatStringsSep " " (
      (map (arg: "-C link-arg=" + arg) [
        "-Wl,--push-state,--no-as-needed"
        "-lEGL"
        "-lwayland-client"
        "-Wl,--pop-state"
      ])
      ++ [ "-C debuginfo=line-tables-only" ]
      ++ lib.optional withNative "-C target-cpu=x86-64-v3"
      ++ lib.optional withLto "-C lto=thin -C opt-level=3"
    );

    NIRI_BUILD_COMMIT = builtins.substring 0 7 finalAttrs.src.rev;
  };

  passthru = {
    providedSessions = [ "niri" ];
    updateArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Scrollable-tiling Wayland compositor";
    homepage = "https://github.com/niri-wm/niri";
    changelog = "https://github.com/niri-wm/niri/releases";
    license = lib.licenses.gpl3Only;
    mainProgram = "niri";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
