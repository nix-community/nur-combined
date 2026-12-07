# Irori nightly source build (Linux-only).
#
# Toolchain comes from the rust-overlay flake input's package exports,
# pinned to the channel in upstream's rust-toolchain.toml (1.95; bump
# together). No overlay application needed. Plain nixpkgs (e.g. NUR
# evaluation) path falls back to nixpkgs' stable toolchain. System libs mirror
# upstream flake.nix plus the README's GPUI requirements; only
# `irori-sign-in` needs GTK/WebKit.
{
  lib,
  stdenv,
  makeRustPlatform,
  rustPlatform,
  inputs ? (import ../../.tack) { },
  writeShellScriptBin,
  bubblewrap,
  umu-launcher,
  pkg-config,
  wrapGAppsHook3,
  autoPatchelfHook,
  src,
  version,
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  glib,
  glib-networking,
  libayatana-appindicator,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  fontconfig,
  freetype,
  libx11,
  libxcb,
  udev,
  sqlite,
  gst_all_1,
  ...
}:
let
  # Grab the pinned toolchain straight from the overlay flake's per-system
  # package exports -- no overlay application, no second nixpkgs import.
  # Guarded lookups keep eval safe on systems the overlay doesn't cover.
  toolchain = (inputs.rust-overlay.packages.${stdenv.hostPlatform.system} or { }).rust_1_95_0 or null;
  rustPlatform' =
    if toolchain != null then
      makeRustPlatform {
        cargo = toolchain;
        rustc = toolchain;
      }
    else
      rustPlatform;
  # Upstream flake.nix wraps bwrap to fix two game-runtime issues: stripped
  # `--setenv VAR` pairs (empty value) break launch env, and MangoHud config
  # under $HOME is invisible inside the container. Mirror that here.
  bwrapFix = writeShellScriptBin "bwrap" ''
    args=()
    home=""
    while [ $# -gt 0 ]; do
      if [ "$1" = -- ]; then
        cfg="$home/.config/MangoHud"
        if [ -n "$home" ] && [ -d "$cfg" ] && [ ! -L "$cfg" ]; then
          args+=(--ro-bind "$cfg" "$cfg")
        fi
        args+=("$@")
        break
      fi
      if [ "$1" = --setenv ] && [ "$3" = --setenv ]; then
        args+=("$1" "$2" "")
        shift 2
        continue
      fi
      if [ "$1" = --setenv ] && [ "$2" = HOME ]; then
        home="$3"
      fi
      args+=("$1")
      shift
      if [ "''${args[-1]}" = --tmpfs ] && [ "$1" = /run ]; then
        args+=("$1" --ro-bind-try /run/current-system /run/current-system)
        shift
      fi
    done
    exec ${bubblewrap}/bin/bwrap "''${args[@]}"
  '';
in
rustPlatform'.buildRustPackage {
  pname = "irori";
  inherit version src;

  cargoLock.lockFile = src + "/Cargo.lock";

  cargoBuildFlags = [
    "-p"
    "irori"
    "-p"
    "irori-sign-in"
  ];

  # Game-launcher test suite needs display/network; unsuitable for sandbox.
  doCheck = false;

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook3
    autoPatchelfHook
  ];

  buildInputs = [
    gtk3
    webkitgtk_4_1
    libsoup_3
    glib
    glib-networking
    libayatana-appindicator
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    fontconfig
    freetype
    libx11
    libxcb
    udev
    sqlite
    stdenv.cc.cc.lib
  ]
  ++ (with gst_all_1; [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-libav
  ]);

  runtimeDependencies = map lib.getLib [
    gtk3
    webkitgtk_4_1
    libsoup_3
    glib
    glib-networking
    libayatana-appindicator
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    fontconfig
    freetype
    libx11
    libxcb
    udev
    sqlite
  ];

  # nixpkgs' cargo hooks build with `--target <triple>`, so binaries live
  # under target/<triple>/release, not target/release.
  postInstall = ''
    install -Dm755 target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/irori target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/irori-sign-in -t $out/bin
    install -Dm644 packaging/irori.desktop -t $out/share/applications
    install -Dm644 packaging/irori.svg -t $out/share/icons/hicolor/scalable/apps
    install -Dm644 packaging/linux/app.irori.Irori.metainfo.xml -t $out/share/metainfo
    install -Dm644 LICENSE -t $out/share/licenses/irori
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : ${
        lib.makeBinPath [
          umu-launcher
          bwrapFix
        ]
      }
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ vulkan-loader ]}
    )
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$(mktemp -d) $out/bin/irori --version
    runHook postInstallCheck
  '';

  meta = {
    description = "A native game launcher that gathers your game libraries";
    homepage = "https://irori.app";
    license = lib.licenses.gpl3Plus;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "irori";
    maintainers = with lib.maintainers; [ toyvo ];
  };
}
