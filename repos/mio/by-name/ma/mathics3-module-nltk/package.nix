{
  lib,
  fetchFromGitHub,
  fetchPypi,
  python3Packages,
  callPackage,
  fetchurl,
  stdenvNoCC,
  unzip,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  moduleBase = callPackage ../mathics3-module-base/package.nix { };
  nltkCorpora = stdenvNoCC.mkDerivation {
    pname = "mathics-nltk-corpora";
    version = "2026-12-11";
    dontUnpack = true;
    nativeBuildInputs = [ unzip ];
    wordnet = fetchurl {
      url = "https://raw.githubusercontent.com/nltk/nltk_data/gh-pages/packages/corpora/wordnet.zip";
      hash = "sha256-y9pepu7382qXpD1KdfheB/zLtPI2V9J7TMvJPiZGq1k=";
    };
    wordnetIc = fetchurl {
      url = "https://raw.githubusercontent.com/nltk/nltk_data/gh-pages/packages/corpora/wordnet_ic.zip";
      hash = "sha256-qTGzS7kBOsPBKR9kyBL9A5gCmVorEka491JegggBEOM=";
    };
    sentiwordnet = fetchurl {
      url = "https://raw.githubusercontent.com/nltk/nltk_data/gh-pages/packages/corpora/sentiwordnet.zip";
      hash = "sha256-tmh2oXqutMfHyNL1uyz5H94W4bduJCHlSA/t0XrSSME=";
    };
    installPhase = ''
      mkdir -p "$out/share/nltk_data/corpora"
      unzip -q "$wordnet" -d "$out/share/nltk_data/corpora"
      unzip -q "$wordnetIc" -d "$out/share/nltk_data/corpora"
      unzip -q "$sentiwordnet" -d "$out/share/nltk_data/corpora"
    '';
  };
  spacyModel = python3Packages.buildPythonPackage {
    pname = "en-core-web-md";
    version = "3.8.0";
    format = "wheel";
    src = fetchurl {
      url = "https://github.com/explosion/spacy-models/releases/download/en_core_web_md-3.8.0/en_core_web_md-3.8.0-py3-none-any.whl";
      hash = "sha256-XmMp/j/s7bHRoCw+ohcu4P7ebOpuSu+2oC2DLbp4oxA=";
    };
    pipInstallFlags = [ "--no-deps" ];
    dependencies = [ python3Packages.spacy ];
  };
  patternLite = python3Packages.buildPythonPackage {
    pname = "PatternLite";
    version = "3.6";
    pyproject = true;
    src = fetchPypi {
      pname = "PatternLite";
      version = "3.6";
      hash = "sha256-v8iQdg3S3+yJ8LARZ++aRgsx7LmtjOvNSzeYqWpi4mA=";
    };
    postPatch = ''
      substituteInPlace pattern/text/en/wordnet/__init__.py \
        --replace-fail 'import nltk' 'import nltk; nltk.data.path.insert(0, "${nltkCorpora}/share/nltk_data")'
    '';
    build-system = with python3Packages; [
      setuptools
      wheel
    ];
    dependencies = with python3Packages; [
      numpy
      scipy
      nltk
    ];
  };
in
python3Packages.buildPythonPackage {
  pname = "Mathics3-Module-nltk";
  version = "0-unstable-2026-04-19";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-nltk";
    rev = "caa51d4c4f5848cf3295e6e46c4c8b25d571f565";
    hash = "sha256-k2YgEtzLa4xRY0D1ZaAiNG5133bzt1X+OUYx8dydKIU=";
  };

  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail 'cmdclass={"egg_info": CustomCommands},' 'cmdclass={},'
    substituteInPlace pyproject.toml \
      --replace-fail 'wasabi<1.1.0,>=0.8.2' 'wasabi>=0.8.2'
  '';

  build-system = with python3Packages; [
    setuptools
    mathicsCore
    moduleBase
    patternLite
    langid
    matplotlib
    mpmath
    numpy
    pycountry
    pyenchant
    scipy
    spacy
    spacyModel
    wasabi
  ];
  dependencies = with python3Packages; [
    mathicsCore
    moduleBase
    click
    joblib
    langid
    llvmlite
    nltk
    mpmath
    patternLite
    pyenchant
    pycountry
    spacy
    wasabi
  ];
  pythonImportsCheck = [ "pymathics.natlang" ];

  meta = {
    description = "Natural language processing module for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Module-nltk";
    license = lib.licenses.gpl3Plus;
  };
}
