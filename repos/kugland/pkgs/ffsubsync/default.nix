{
  lib,
  python312Packages,
  auditok,
  pysubs2,
}:
python312Packages.buildPythonPackage rec {
  pname = "ffsubsync";
  version = "0.5.1";
  src = python312Packages.fetchPypi {
    inherit pname version;
    sha256 = "sha256-kaV3JNlYOfLoYXWIUuMgeJ+wA8T4w0MrPs2SjZ32XrU=";
  };
  pyproject = true;
  build-system = with python312Packages; [ setuptools ];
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
    (with python312Packages; [
      chardet
      charset-normalizer
      faust-cchardet
      ffmpeg-python
      numpy
      rich
      srt
      tqdm
      typing-extensions
      webrtcvad
    ])
    ++ [
      (auditok.override {
        python3Packages = python312Packages;
      })
      (pysubs2.override {
        python3Packages = python312Packages;
      })
    ];
  meta = with lib; {
    description = "Automagically synchronize subtitles with video";
    homepage = "https://github.com/smacke/ffsubsync";
    license = licenses.mit;
    maintainers = [ lib.maintainers.kugland ];
    mainProgram = "ffsubsync";
  };
}
