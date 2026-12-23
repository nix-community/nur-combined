{
  lib,
  buildPythonApplication,
  fetchFromGitHub,
  setuptools,
  argostranslate,
  beautifulsoup4,
  lxml,
  pymupdf,
  pysrt,
  nix-update-script,
}:

buildPythonApplication (finalAttrs: {
  pname = "argos-translate-files";
  version = "1.4.4";
  pyproject = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "LibreTranslate";
    repo = "argos-translate-files";
    # tag = "v${finalAttrs.version}";
    # https://github.com/LibreTranslate/argos-translate-files/pull/21
    rev = "9f6828a43fdea4a8a0abe3266b2bd1bf35c93902";
    hash = "sha256-Nq8HxDXZo/cpcLVL5vRbw9EmBVkdd2GvAiYZmjzcvOc=";
  };

  # argos-translate-lt is LibreTranslate's fork of argos-translate
  # https://github.com/LibreTranslate/argos-translate
  # see also
  # pkgs/development/python-modules/argostranslate/ChatGPT-Explain-package-differences-20261220-1837.md
  postPatch = ''
    # unpin versions
    # use argostranslate
    sed -i -E 's/[>=]=.*//; s/argos-translate-lt/argostranslate/' requirements.txt
  '';

  build-system = [
    setuptools
  ];

  dependencies = [
    argostranslate
    beautifulsoup4
    lxml
    pymupdf
    pysrt
  ];

  pythonImportsCheck = [
    "argostranslatefiles"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Translate files using Argos Translate";
    homepage = "https://github.com/LibreTranslate/argos-translate-files";
    # FIXME eval error: cannot coerce null to a string: null
    # changelog = "https://github.com/LibreTranslate/argos-translate-files/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "argos-translate-files";
  };
})
