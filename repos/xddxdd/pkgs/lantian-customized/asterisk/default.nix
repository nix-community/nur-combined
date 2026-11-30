{
  fetchFromGitHub,
  lib,
  callPackage,
  asterisk,
  opencore-amr,
  opus,
  spandsp3,
  codec2,
  libvorbis,
  vo-amrwbenc,
  wget,
  curl,
}:
let
  asteriskAmrSrc = fetchFromGitHub {
    owner = "traud";
    repo = "asterisk-amr";
    rev = "420ab33f236e15955351e45bf9fbb256228afe21";
    hash = "sha256-Q8q2fF7MtMlyrVYABaM9V5C0FJj0g9oihE6TLsoe28E=";
  };
  asteriskEvsSrc = fetchFromGitHub {
    owner = "traud";
    repo = "asterisk-evs";
    rev = "c31d342330ddb6e11cb4ac7b516ac5ea409c1fb8";
    hash = "sha256-soayTFbl0FHkH4ZxaeL+ApDsJ2e3CDIIW0KX5rzAAAM=";
  };
  asteriskGsmEfrSrc = fetchFromGitHub {
    owner = "traud";
    repo = "asterisk-gsm-efr";
    rev = "e91ef643a7ff341e1fdaa1c6ff63b3cdc52ac8b4";
    hash = "sha256-EzQA+j2QBilNWgoPzcNEkf/3XO6XNl8ygDD6Q65tdFk=";
  };

  # The Digium codec_opus only has a mono encoder: it turns every call into one
  # sampling_rate/50 sample frame, so a stereo stream gets encoded twice as fast
  # as it is played.  traud's open source module is used instead, with the
  # patch below sizing the frame and the bitrate by the channel count the
  # translator is handed.
  asteriskOpusSrc = fetchFromGitHub {
    owner = "traud";
    repo = "asterisk-opus";
    rev = "058319d6ad464c79bbea71cf589883af62a18548";
    hash = "sha256-7qdma5ZABxkOpsw8etaxX9W062Dy5c5X3D7JtAL8/NM=";
  };

  _3gpp-evs = callPackage ./3gpp-evs.nix { };

  # Upstream codec_evs.patch and codec_gsm_efr.patch were written against
  # Asterisk 13 with two lines of context. On Asterisk 22 patch falls back to
  # fuzz and inserts ast_rtp_engine_load_format() calls into unrelated
  # functions; in ast_rtp_lookup_mime_subtype2 the call also deadlocks on
  # mime_types_lock. Both are vendored here, regenerated against 22.11 with
  # five lines of context so they apply exactly.
  #
  # Patches that use patch -p0
  myPatches = [
    "${asteriskAmrSrc}/codec_amr.patch"
    "${asteriskAmrSrc}/build_tools.patch"
    ./codec_evs.patch
    "${asteriskEvsSrc}/build_evs.patch"
    "${asteriskEvsSrc}/force_limitations.patch"
    ./codec_gsm_efr.patch
  ];

  myExtraFiles = [
    # sources.asterisk-alaw16.src
    asteriskAmrSrc
    asteriskEvsSrc
    asteriskGsmEfrSrc
  ];
in
(asterisk.override { withOpus = false; }).overrideAttrs (old: {
  __structuredAttrs = true;
  strictDeps = true;
  # With strictDeps, buildInputs no longer land on PATH; asterisk's bundled
  # pjproject configure requires a download utility (wget/curl) to be present.
  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
    wget
    curl
  ];
  prePatch =
    (lib.concatStrings (builtins.map (p: "cp -r ${p}/* ./\n") myExtraFiles)) + (old.prePatch or "");

  postPatch =
    (lib.concatStrings (builtins.map (p: "echo ${p}; patch -p0 < ${p}\n") myPatches))
    + (old.postPatch or "");

  # Patches that use patch -p1
  patches = [
    ./mp3player-use-ffmpeg.patch
  ];

  preConfigure = ''
    cp ${./pjsip-disable-sips-check.patch} ./third-party/pjproject/patches/pjsip-disable-sips-check.patch
  ''
  + (old.preConfigure or "");

  buildInputs = (old.buildInputs or [ ]) ++ [
    opus
    _3gpp-evs
    opencore-amr
    codec2
    libvorbis
    spandsp3
    vo-amrwbenc
  ];

  preBuild = (old.preBuild or "") + ''
    sed -i "s/MENUSELECT_ADDONS=.*/MENUSELECT_ADDONS=chan_mobile res_config_mysql/" menuselect.makeopts
    export MAKEFLAGS=-j$(nproc)
  '';

  # Asterisk can only build the modules that ship with the tarball, so compile
  # codec_opus on its own against the tree's headers.
  postInstall = (old.postInstall or "") + ''
    mkdir opus-build && cp ${asteriskOpusSrc}/codecs/* opus-build/
    patch -p0 -d opus-build < ${./codec_opus_channel_aware.patch}
    $CC -fPIC -shared -O2 -Wall \
      -DAST_MODULE='"codec_opus"' \
      -DAST_MODULE_SELF_SYM=__internal_codec_opus_self \
      -I. -Iinclude -I${lib.getDev opus}/include \
      -o codec_opus.so opus-build/codec_opus.c \
      -L${lib.getLib opus}/lib -Wl,-rpath,${lib.getLib opus}/lib -lopus
    install -Dm755 codec_opus.so $out/lib/asterisk/modules/codec_opus.so
  '';

  passthru.updateScript = [ (toString ./update.sh) ];
  meta = old.meta // {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Asterisk with Lan Tian modifications";
    platforms = [ "x86_64-linux" ];
  };
})
