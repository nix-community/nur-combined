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
  lto ? "thin",
  meta,
  ...
}:

rustPlatform.buildRustPackage {
  pname = "rscode-app";
  inherit src version meta;

  patches = [
    ./pr-1693-webview-wayland-clipboard.patch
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
