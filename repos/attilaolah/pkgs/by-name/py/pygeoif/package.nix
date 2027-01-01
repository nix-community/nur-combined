{
  buildPythonPackage,
  hypothesis,
  lark,
  lib,
  more-itertools,
  pytestCheckHook,
  setuptools,
  shapely,
  source,
  typing-extensions,
}:
buildPythonPackage {
  pname = "pygeoif";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  dependencies = [typing-extensions];

  nativeCheckInputs = [
    hypothesis
    lark
    more-itertools
    pytestCheckHook
    shapely
  ];

  pythonImportsCheck = ["pygeoif"];

  meta = {
    description = "GeoJSON-like protocol for geo-spatial (GIS) vector data";
    homepage = "https://github.com/cleder/pygeoif";
    license = lib.licenses.lgpl21Plus;
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
