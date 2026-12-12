{
  lib,
  stdenv,
  fetchurl,
  nasm,
  pkg-config,
  withWebM ? true,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = if withWebM then "ps-ffmpeg-webm" else "ps-ffmpeg";
  # Both ext-ffmpeg-core forks build FFmpeg 7.1.1 with a restricted codec set.
  version = "7.1.1";

  src = fetchurl {
    url = "https://ffmpeg.org/releases/ffmpeg-${finalAttrs.version}.tar.xz";
    hash = "sha256-czmEOV4Nu+XARqvaLcSaVUTn4OHiNmu6hJIirp46A7E=";
  };

  patches = lib.optionals (stdenv.hostPlatform.isDarwin && stdenv.hostPlatform.isAarch64) [
    (fetchurl {
      # The Apple assembler rejects trailing comments on these .ifc directives.
      url = "https://raw.githubusercontent.com/microsoft/vcpkg/df8bfe519564ae001903e5cdd32af0999531ef71/ports/ffmpeg/0020-fix-aarch64-libswscale.patch";
      hash = "sha256-EQbrZ0s86coEE6kaR1kIdYpstsBsK9SsmfIxYL8a1YA=";
    })
  ];

  nativeBuildInputs = [
    nasm
    pkg-config
  ];

  configureFlags = [
    "--cc=${stdenv.cc.targetPrefix}cc"
    "--enable-static"
    "--disable-shared"
    "--enable-pic"
    "--disable-autodetect"
    "--disable-doc"
    "--disable-debug"
    "--disable-programs"
    "--disable-everything"
    "--enable-decoder=aac,aac_latm,atrac3,atrac3p,atrac9,mp3,pcm_s16le,pcm_s8,h264,mpeg4,mpeg2video,mjpeg,mjpegb,hevc"
    "--enable-encoder=pcm_s16le,ffv1,mpeg4,ljpeg,mjpeg"
    "--enable-demuxer=hevc,h264,m4v,mp3,mpegvideo,mpegps,mjpeg,mov,avi,aac,pmp,oma,pcm_s16le,pcm_s8,wav"
    "--enable-muxer=avi"
    "--enable-parser=h264,mpeg4video,mpegaudio,mpegvideo,mjpeg,aac,aac_latm"
    "--enable-protocol=file"
    "--enable-bsf=mjpeg2jpeg"
  ]
  ++ lib.optionals withWebM [
    "--enable-decoder=vp8,vp9,opus,vorbis"
    "--enable-demuxer=matroska"
    "--enable-parser=vp8,vp9,opus,vorbis"
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    "--enable-appkit"
    "--enable-avfoundation"
    "--enable-coreimage"
    "--enable-audiotoolbox"
    "--enable-videotoolbox"
  ];

  enableParallelBuilding = true;

  postInstall = ''
    install -Dm644 COPYING.LGPLv2.1 "$out/share/ffmpeg/copyright"
  '';

  meta = {
    description = "Static FFmpeg libraries for PlayStation compatibility layers";
    homepage = "https://ffmpeg.org/";
    license = lib.licenses.lgpl21Plus;
    platforms = lib.platforms.unix;
  };
})
