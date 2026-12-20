{
  lib,
  python3Packages,
  ffmpeg-headless,
  auditok,
  pysubs2,
  withSilero ? true,
}:
python3Packages.buildPythonPackage rec {
  pname = "ffsubsync";
  version = "0.5.1";
  src = python3Packages.fetchPypi {
    inherit pname version;
    sha256 = "sha256-kaV3JNlYOfLoYXWIUuMgeJ+wA8T4w0MrPs2SjZ32XrU=";
  };
  pyproject = true;
  build-system = with python3Packages; [ setuptools ];
  # Upstream fetches the silero model via torch.hub at runtime (network access,
  # unpinned code) and feeds it window sizes silero v5+ rejects, so every frame
  # comes out as non-speech. Load it from the silero-vad package instead and
  # run it on 512-sample windows at 16 kHz.
  patches = [ ./silero-vad.patch ];
  # The sdist omits requirements.txt, which setup.py reads. Upstream depends on
  # webrtcvad-wheels; nixpkgs packages the same module as webrtcvad.
  preBuild = ''
    rm ffsubsync/ffsubsync_gui.py
    cat > requirements.txt << EOF
    auditok==0.1.5
    chardet
    charset_normalizer
    faust-cchardet
    ffmpeg-python
    numpy>=1.12.0
    pysubs2>=1.2.0
    rich
    srt>=3.0.0
    tqdm
    typing_extensions
    webrtcvad
    EOF
  '';
  propagatedBuildInputs =
    (with python3Packages; [
      chardet
      charset-normalizer
      faust-cchardet
      (ffmpeg-python.override { ffmpeg = ffmpeg-headless; })
      numpy
      rich
      srt
      tqdm
      typing-extensions
      webrtcvad
    ])
    ++ [
      (auditok.override {
        ffmpeg = ffmpeg-headless;
        withMicrophone = false;
        withPlot = false;
      })
      pysubs2
    ]
    # Needed for --vad silero and fused; torch adds about 2 GiB to the closure.
    ++ lib.optionals withSilero (
      with python3Packages;
      [
        silero-vad
        torch
      ]
    );
  # ffsubsync runs ffmpeg/ffprobe from PATH. Fall back to the headless build
  # so a user's own ffmpeg (e.g. one built with whisper) still takes priority.
  makeWrapperArgs = [
    "--suffix"
    "PATH"
    ":"
    "${lib.getBin ffmpeg-headless}/bin"
  ];
  meta = with lib; {
    description = "Automagically synchronize subtitles with video";
    homepage = "https://github.com/smacke/ffsubsync";
    license = licenses.mit;
    maintainers = [ lib.maintainers.kugland ];
    mainProgram = "ffsubsync";
  };
}
