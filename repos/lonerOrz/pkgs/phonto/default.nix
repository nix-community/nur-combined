{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  wrapGAppsHook4,
  wayland,
  libGL,
  mesa,

  # GStreamer
  gst_all_1,
}:

let
  inherit (gst_all_1)
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-plugins-ugly
    gst-libav
    ;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "phonto";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "museslabs";
    repo = "phonto";
    tag = "v${finalAttrs.version}";
    hash = "sha256-+ZVvPaJvduySyZO2y0A52JrO7m/WsQHUgxhBSAkfUnA=";
  };

  cargoHash = "sha256-RfMssq+rvDvCYLoyjgyMDNlwXxrdmjgD/Jff+UGXo/s=";

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    wayland
    libGL
    mesa

    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-plugins-ugly
    gst-libav
  ];

  dontWrapGApps = !stdenv.hostPlatform.isLinux;

  # Need a Metal device, which Nix builds lack.
  checkFlags = lib.optionals stdenv.hostPlatform.isDarwin [
    "--skip"
    "backend::macos::procedural::tests"
  ];

  meta = {
    description = "GPU-accelerated video wallpaper program for wayland compositors and macos";
    homepage = "https://github.com/museslabs/phonto";
    license = lib.licenses.gpl3Plus;
    platforms = with lib.platforms; linux ++ darwin;
    maintainers = with lib.maintainers; [ lonerOrz ];
    mainProgram = "phonto";
  };
})
