{
  buildPythonPackage,
  hatchling,
  lib,
  pydantic,
  pytestCheckHook,
  shapely,
  source,
}:
buildPythonPackage {
  pname = "geojson-pydantic";
  inherit (source) version src;
  pyproject = true;

  build-system = [hatchling];

  dependencies = [pydantic];

  nativeCheckInputs = [
    pytestCheckHook
    shapely
  ];

  pythonImportsCheck = ["geojson_pydantic"];

  meta = {
    description = "Pydantic data models for the GeoJSON specification";
    homepage = "https://github.com/developmentseed/geojson-pydantic";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
