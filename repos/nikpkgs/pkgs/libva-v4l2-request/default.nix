{
  lib,
  stdenv,
  fetchgit,
  meson,
  ninja,
  pkg-config,
  libva,
  libdrm,
}:

stdenv.mkDerivation {
  pname = "libva-v4l2-request";
  version = "1.2";

  src = fetchgit {
    url = "https://xff.cz/git/libva-v4l2_request";
    rev = "cac6ece0e23ac1f944dd3af266680aff0c3184df";
    hash = "sha256-YKjkw2au8O/ckBJLsCNxVepAJpqryZYKme327QvZ3EI=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
  ];

  buildInputs = [
    libva
    libdrm
  ];

  mesonFlags = [
    "-Ddriverdir=${placeholder "out"}/lib/dri"
  ];

  meta = with lib; {
    description = "LibVA backend for V4L2 stateless video decoders using the Media Request API";
    longDescription = ''
      A VA-API (libva) backend driver for V4L2 stateless video decoders.
      Supports MPEG-2, H.264, HEVC, VP8, VP9 and AV1 when provided by the
      kernel driver.

      To use it, enable hardware.graphics and add this package to
      hardware.graphics.extraPackages, then set:
        LIBVA_DRIVER_NAME = "v4l2_request";
        # Optional: restrict probing to one media controller
        LIBVA_V4L2_REQUEST_MEDIA_PATH = "/dev/media0";
    '';
    homepage = "https://xff.cz/git/libva-v4l2_request";
    changelog = "https://xff.cz/git/libva-v4l2_request/log/";
    license = licenses.gpl3Plus;
    platforms = platforms.linux;
  };
}
