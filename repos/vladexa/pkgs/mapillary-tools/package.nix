{
  fetchFromGitHub,
  ffmpeg,
  lib,
  python3Packages,
  ...
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "mapillary-tools";
  version = "0.15.2";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "mapillary";
    repo = "mapillary_tools";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vmhHWfkp56IH8JqlGLuEkV8t8tAlxTDlanJsvnBzKc0=";
  };

  build-system = with python3Packages; [
    setuptools
    wheel
  ];

  dependencies = with python3Packages; [
    appdirs
    construct
    exifread
    gpxpy
    humanize
    jsonschema
    piexif
    pynmea2
    pysocks
    requests
    tqdm
    typing-extensions
  ];

  pythonRelaxDeps = [ "jsonschema" ];

  propagatedBuildInputs = [ ffmpeg ];

  pythonImportsCheck = [ "mapillary_tools" ];

  meta = {
    description = "Mapillary image and video import pipeline";
    homepage = "https://github.com/mapillary/mapillary_tools";
    changelog = "https://github.com/mapillary/mapillary_tools/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.bsd3;
    mainProgram = "mapillary_tools";
  };
})
