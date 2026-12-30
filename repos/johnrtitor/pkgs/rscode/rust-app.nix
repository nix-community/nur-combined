{
  lib,
  stdenv,
  rustPlatform,
  bun,
  zig_0_17,
  cmake,
  pkg-config,
  sqlite,
  oniguruma,
  openssl,
  zstd,
  alsa-lib,
  fontconfig,
  freetype,
  wayland,
  libGL,
  vulkan-loader,
  libx11,
  libxcb,
  libxkbcommon,
  dbus,
  webkitgtk_4_1,
  libsecret,
  src,
  version,
  vscodeSrc,
  libghostty-vt,
  lto ? "fat",
  meta,
  ...
}:

rustPlatform.buildRustPackage {
  pname = "rscode-app";
  inherit src version meta;

  patches = [
    # Tier 1: Hyprland / Wayland / Webview stability
    ./pr-1693-webview-wayland-clipboard.patch
    ./pr-1859-webview-wayland-selection.patch
    ./pr-1978-webview-linux-cursor.patch
    ./pr-2016-webview-navigator-clipboard.patch
    ./pr-2068-media-preview-copy-image.patch
    ./pr-1337-webview-linux-cert-trust.patch
    ./pr-1533-wayland-teardown-selection.patch

    # Tier 2: Linux / Shell / Nix / Editor workflow
    ./pr-1327-terminal-linux-settings.patch
    ./pr-1737-terminal-osc8-links.patch
    ./pr-2052-terminal-unicode-block-glyphs.patch
    ./pr-1875-files-symlink-watches.patch
    ./pr-1736-exthost-save-reentrancy.patch
    ./pr-2053-exthost-globalstate-sync.patch
    ./pr-1535-treesitter-utf8-boundary.patch
    ./pr-1526-tree-view-query-icon.patch

    # Already merged on upstream main since v1.151.0.6
    ./pr-1940-gpui-ignore-standalone-alt.patch
    ./pr-2031-editor-skip-clipboard-reads.patch
    ./pr-1993-linux-reject-window-no-display.patch
    ./pr-1953-webview-contributed-colors.patch
    ./pr-1692-terminal-restore-shell-integration.patch
  ];

  cargoRoot = "native";
  buildAndTestSubdir = "native";
  cargoHash = (lib.importJSON ./sources.json).cargoHash;

  cargoBuildFlags = [
    "--locked"
    "-p"
    "app"
  ];

  doCheck = false;
  dontUseZigBuild = true;
  dontUseZigCheck = true;
  dontUseZigInstall = true;
  dontUseZigConfigure = true;

  nativeBuildInputs = [
    bun
    cmake
    pkg-config
    zig_0_17
  ];

  buildInputs = [
    sqlite
    oniguruma
    openssl
    zstd
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    dbus
    fontconfig
    freetype
    libsecret
    libx11
    libxcb
    libxkbcommon
    wayland
    webkitgtk_4_1
  ];

  env = {
    VSCODE_SRC = vscodeSrc;
    ZIG = lib.getExe zig_0_17;
    GHOSTTY_ZIG_SYSTEM_DIR = libghostty-vt.deps;
    RSCODE_COMMIT = "v${version}";
    RSCODE_DATE = "1980-01-01T00:00:00Z";
    CARGO_PROFILE_RELEASE_DEBUG = "false";
    CARGO_PROFILE_RELEASE_LTO = lto;
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1";
  };

  postPatch = ''
    # Apply the VS16 fix that libghostty-vt-sys skips for local sources.
    cp -R ${libghostty-vt.src} ghostty
    chmod -R u+w ghostty
    substituteInPlace ghostty/src/terminal/Terminal.zig \
      --replace-fail 'const emoji = prev_props.grapheme_break == .extended_pictographic;' \
        'const emoji = prev_props.grapheme_break == .extended_pictographic or prev_props.grapheme_break == .emoji_modifier_base;'

    # Make crateNotices importable by the resources staging script.
    substituteInPlace port/tools/package/app-files.ts \
      --replace-fail 'async function crateNotices(' 'export async function crateNotices('
  '';

  preBuild = ''
    export HOME="$TMPDIR"
    export GHOSTTY_SOURCE_DIR="$PWD/ghostty"
    unset AWS_LC_SYS_USE_SYSTEM
  '';

  postInstall = ''
    pushd "$NIX_BUILD_TOP/source"
    bun -e 'import { crateNotices } from "./port/tools/package/app-files.ts";
      await Bun.write(process.env.out + "/share/notices.txt", await crateNotices("treesitter"))'
    popd
  '';

  postFixup = ''
    # dlopen()ed at runtime (GPU/Wayland); avoid leaking LD_LIBRARY_PATH to child processes.
    patchelf "$out/bin/rscode" \
      --add-rpath ${
        lib.makeLibraryPath [
          libGL
          vulkan-loader
          wayland
        ]
      } \
      --add-needed libvulkan.so.1 \
      --add-needed libwayland-client.so.0 \
      --add-needed libGL.so.1

    patchelf --shrink-rpath "$out/bin/rscode"
  '';
}
