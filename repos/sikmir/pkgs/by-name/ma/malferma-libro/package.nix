{
  lib,
  fetchFromGitHub,
  python3Packages,
  gobject-introspection,
  poppler-utils,
  wrapGAppsHook3,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "malferma-libro";
  version = "0.8.0-1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "gagafes";
    repo = "malferma-libro";
    tag = "v${finalAttrs.version}";
    hash = "sha256-GprrbSyElmJyUt/h4jDzRS1hBC8sxPzkuqZHT5zQ3N0=";
  };

  build-system = with python3Packages; [ setuptools ];

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsHook3
  ];

  dependencies = with python3Packages; [
    defusedxml
    markdown-it-py
    mdit-py-plugins
    pygobject3
  ];

  doCheck = false;

  nativeCheckInputs = with python3Packages; [
    pytestCheckHook
  ];

  preFixup = ''
    wrapProgram $out/bin/malferma-libro --prefix PATH : ${poppler-utils}/bin
  '';

  meta = {
    description = "A GTK e-book reader with a local library and OPDS catalogs";
    homepage = "https://github.com/gagafes/malferma-libro";
    license = lib.licenses.gpl3;
    maintainers = [ lib.maintainers.sikmir ];
    mainProgram = "malferma-libro";
  };
})
