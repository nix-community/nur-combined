# Shared builder for the storytold Craft App Suite releases.
#
# Every app publishes identical tarballs:
#   <app>-<version>-linux-<arch>.tar.gz containing <app>-<version>-linux-<arch>/{bin,share}
# with share/ already following the freedesktop layout and a SHA256SUMS.txt
# per release. The app list is ./apps.nix; pins live in ./<app>/sources.json.
{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  dbus,
  alsa-lib,
  fontconfig,
  libglvnd,
  libx11,
  libxcursor,
  libxi,
  libxcb,
  libxkbcommon,
  vulkan-loader,
  wayland,
}: upstream: description: let
  pname = "${upstream}-bin";
  homepage = "https://github.com/storytold/${upstream}";
  sources = lib.importJSON ./${upstream}/sources.json;
  inherit (sources) version;
  inherit (stdenvNoCC.hostPlatform) system;
  arch = lib.head (lib.splitString "-" system);

  src = fetchurl {
    url = "https://github.com/storytold/${upstream}/releases/download/v${version}/${upstream}-${version}-linux-${arch}.tar.gz";
    sha256 = sources.${system} or (throw "Unsupported system for ${pname}: ${system}");
  };

  # Mirrors the upstream Arch depends lists: the pure-Rust winit/wgpu
  # binaries dlopen() the windowing, GPU and session libraries at runtime,
  # so they must be on LD_LIBRARY_PATH, not just in buildInputs.
  runtimeLibs = [
    alsa-lib # cpal audio playback dlopens libasound.so.2 (soundcraft, filmcraft, effectcraft, deckcraft)
    dbus
    fontconfig
    libglvnd
    libx11
    libxcursor
    libxi
    libxcb
    libxkbcommon
    stdenv.cc.cc.lib
    vulkan-loader
    wayland
  ];
in
  stdenvNoCC.mkDerivation {
    inherit pname version src description homepage;

    nativeBuildInputs = [
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = runtimeLibs;

    # The release tarball has a single top-level directory:
    # <upstream>-<version>-linux-<arch>/{bin,share}
    sourceRoot = "${upstream}-${version}-linux-${stdenvNoCC.hostPlatform.parsed.cpu.name}";

    installPhase = ''
      runHook preInstall

      install -d "$out/bin" "$out/lib/${pname}" "$out/share"

      # GUI binary plus the headless CLI companion every app ships.
      install -Dm755 "bin/${upstream}" "$out/lib/${pname}/${upstream}"
      if [ -f "bin/${upstream}-cli" ]; then
        install -Dm755 "bin/${upstream}-cli" "$out/lib/${pname}/${upstream}-cli"
      fi

      # share/ follows the freedesktop layout (applications, icons, mime,
      # metainfo, doc); its Exec lines point at the unwrapped binary name,
      # which the wrappers below provide.
      cp -r "share/." "$out/share/"

      for exe in "$out/lib/${pname}"/*; do
        name=$(basename "$exe")
        makeWrapper "$exe" "$out/bin/$name" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
      done

      runHook postInstall
    '';

    meta = {
      inherit description homepage;
      license = with lib.licenses; [mit asl20];
      mainProgram = upstream;
      platforms = ["x86_64-linux" "aarch64-linux"];
      maintainers = [];
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
    };
  }
