{
  alvr,
  android-tools,
  fetchFromGitHub,
  ffmpeg_8,
  glibc,
  lib,
  maintainer,
  makeBinaryWrapper,
  nix-update-script,
  replaceVars,
  rustPlatform,
  shaderc,
  vulkan-headers,
  x264,
  zstd,
}:

let
  src = fetchFromGitHub {
    fetchSubmodules = true;
    hash = "sha256-PoCkWE/mFO2Hv4uwN6ook8OysiLxpCR1IaGxn6ipox4=";
    owner = "alvr-org";
    repo = "ALVR";
    rev = "d20d507b1f7184702f59f93730c1ffeaa14e8df5";
  };

  # ALVR main uses FFmpeg 8.1 and patches its encoder; Nixpkgs ALVR uses FFmpeg 6.0.
  ffmpeg-alvr =
    (ffmpeg_8.override {
      hash = "sha256-FdKhhCveEo5UodEoyUh3aBHABv3OT2VXmwBXE1ce3p0=";
      version = "8.1";
      withDocumentation = false;
      withHardcodedTables = false;
      withHtmlDoc = false;
      withManPages = false;
      withPodDoc = false;
      withTxtDoc = false;
    }).overrideAttrs
      (oldAttrs: {
        doCheck = false;
        patches =
          oldAttrs.patches
          ++ map (name: src + "/alvr/xtask/patches/${name}") [
            "0001-lavu-hwcontext_vulkan-Fix-importing-RGBx-frames-to-C.patch"
            "0002-vaapi_encode-Force-enable-global-header.patch"
            "0003-vaapi_encode_h265-Set-vui_parameters_present_flag.patch"
            "0004-vaapi_encode-Allow-to-dynamically-change-bitrate-and.patch"
            "0005-vaapi_encode-Add-filler_data-option.patch"
            "0006-Add-AV_VAAPI_DRIVER_QUIRK_HEVC_ENCODER_ALIGN_64_16-f.patch"
          ];
      });
in
(alvr.override { inherit ffmpeg-alvr; }).overrideAttrs (oldAttrs: {
  # zstd-sys requires libzstd.pc when using Nixpkgs' system-library configuration.
  buildInputs = oldAttrs.buildInputs ++ [ zstd ];

  # buildRustPackage captures the release cargoHash before overrideAttrs runs.
  cargoDeps = rustPlatform.fetchCargoVendor {
    hash = "sha256-hO7Bqe5hqOwfZeeNECCGHEeNmXU1GxxEr2YSQTHDLJE=";
    inherit src;
  };

  meta = oldAttrs.meta // {
    changelog = "https://github.com/alvr-org/ALVR/commits/main/";
    maintainers = oldAttrs.meta.maintainers ++ [ maintainer ];
  };

  nativeBuildInputs = oldAttrs.nativeBuildInputs ++ [
    # The hook clears linker flags; pass static linking and libc directly to its compiler.
    (makeBinaryWrapper.overrideAttrs (attrs: {
      cc = "${attrs.cc} -static -L${glibc.static}/lib";
    }))
    shaderc
  ];

  passthru = oldAttrs.passthru // {
    # ALVR release tags do not track main.
    updateScript = nix-update-script {
      extraArgs = [
        # The derivation comes from an override, so nix-update would look in nixpkgs.
        "--override-filename=pkgs/alvr-git/default.nix"
        "--version=branch=main"
      ];
    };
  };

  postInstall = ''
    install -Dm755 ${src}/alvr/xtask/resources/alvr.desktop $out/share/applications/alvr.desktop
    install -Dm644 ${src}/resources/ALVR-Icon.svg $out/share/icons/hicolor/scalable/apps/alvr.svg

    # Direct mode no longer generates the Vulkan layer's share directory.
    mkdir -p $out/{libexec,lib/alvr,share}
    cp -r ./build/alvr_streamer_linux/lib64/. $out/lib
    cp -r ./build/alvr_streamer_linux/libexec/. $out/libexec
    ln -s $out/lib $out/lib64

    # ALVR looks for adb beside its binaries when installing the Quest client.
    mkdir -p $out/bin/platform-tools
    # Static linking lets the wrapper clear Steam's incompatible library path before loading adb.
    makeBinaryWrapper ${android-tools}/bin/adb "$out/bin/platform-tools/adb" \
      --unset LD_LIBRARY_PATH
  '';

  # The release patch targets an older build script and its FFmpeg 6.0 dependency.
  patches = [
    # Upstream dropped Linux direct mode when it replaced master with main.
    ./linux-direct-mode.patch
    # SteamVR's old Qt crashes when it loads the system's OpenSSL 3.
    ./link-legacy-openssl.patch
    (replaceVars ./fix-finding-libs.patch {
      ffmpeg = lib.getDev ffmpeg-alvr;
      vulkanHeaders = lib.getDev vulkan-headers;
      x264 = lib.getDev x264;
    })
    ./enable-wireless-toggle.patch
    ./use-bundled-adb.patch
  ];

  pname = "alvr-git";

  # This replaces Nixpkgs' substitutions, which fix release-only code and fail when they find no match.
  postPatch = ''
    # Direct mode replaces these files, but the build would still compile them.
    rm -r alvr/{vrcompositor_wrapper,vulkan_layer}
    rm alvr/server_openvr/cpp/platform/linux/{CEncoder,EncodePipelineSW,FormatConverter,FrameRender}.{cpp,h} \
      alvr/server_openvr/cpp/platform/linux/Renderer.h

    # ALVR embeds compiled shaders, which linux-direct-mode.patch cannot update.
    for shader in alvr/server_openvr/cpp/platform/linux/shader/{ffr,quad}.comp; do
      glslc -O "$shader" -o "$shader.spv"
    done
  '';

  inherit src;
  version = "20.14.1-unstable-2026-12-22";
})
