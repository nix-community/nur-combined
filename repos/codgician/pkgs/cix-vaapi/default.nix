{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  cix-libva,
  libdrm,
  cix-vpu-driver,
  cix-media-engine,
  nix-update-script,
}:

# CIX P1 VA-API back-end. Builds a libVA driver (`libcix_va_drv_video.so`)
# that drives the VPU through V4L2 M2M ioctls and uses the CIX Media Engine
# for video processing. The 2026Q2 driver requires CIX's matching libva headers
# for its AV1 picture-parameter extension; BSP paths are replaced with Nix store
# inputs for the VPU control header and CME.
stdenv.mkDerivation {
  pname = "cix-vaapi";
  # Upstream has no version stamp or tags; fall back to the
  # nixpkgs-conventional `0-unstable-<commit-date>` form. The source
  # rev pinned below identifies the exact snapshot.
  version = "0-unstable-2026-07-20";

  src = fetchFromGitHub {
    owner = "cixtech";
    repo = "cix_vaapi";
    rev = "6e03daa4174f9cb704a7bb94024bf29ade09d4e3";
    hash = "sha256-363d/J+kpPGOQ8jHj+LNMyIx2TDLqF0ojdSG8hDam/A=";
  };

  patches = [
    # Upstream decodes HEVC only with the raw SPS that CIX's own ffmpeg may pass.
    ./hevc-decode.patch
    # Upstream crashes with two codecs in one process, and waits 15 s for each
    # picture that the VPU drops from a damaged stream.
    ./threads-and-lost-pictures.patch
    # Upstream takes 1 GiB for each 4K 10-bit decoder, and refuses the 33rd
    # picture that a client holds.
    ./frame-memory.patch
    # Upstream ignores requests for an intra picture, and reports a coded buffer
    # as done that never was.
    ./encode-restart.patch
    # Upstream makes key frames that no client asked for, wherever the period ends
    # that a client names for its rate control.
    ./encode-key-frames.patch
    # Upstream maps a frame anew each time that a client reads or writes it.
    ./keep-mapped.patch
  ];

  nativeBuildInputs = [
    cmake
    pkg-config
  ];

  buildInputs = [
    cix-libva
    libdrm
    cix-media-engine
  ];

  # AV1 decodes only for clients that pass its raw headers through an extension
  # of CIX's libva, which none does; the others wait for frames that never come.
  # Not listing it leaves AV1 to their software decoders.
  #
  # The VPU control header is kernel-independent; the top-level
  # `cix-vpu-driver` (built against nixpkgs' default kernel) provides it.
  postPatch = ''
    substituteInPlace devices/v4l2/v4l2_stateful_device.cpp \
      --replace-fail 'EnumProfiles(V4L2_CID_MVE_VIDEO_AV1_PROFILE, false);' ""
    substituteInPlace CMakeLists.txt \
      --replace-fail "''${CMAKE_SYSROOT}/usr/share/cix/include" \
                     '${cix-vpu-driver}/include/cix' \
      --replace-fail "''${CMAKE_SYSROOT}/usr/include/cme" \
                     '${cix-media-engine}/include/cme'
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 libcix_va_drv_video.so \
      "$out/lib/dri/cix_drv_video.so"
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "VA-API back-end for the CIX P1 VPU";
    homepage = "https://github.com/cixtech/cix_vaapi";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ codgician ];
    platforms = [ "aarch64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
}
