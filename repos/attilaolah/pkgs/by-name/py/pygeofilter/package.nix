{
  buildPythonPackage,
  click,
  dateparser,
  lark,
  lib,
  pygeoif,
  pytestCheckHook,
  setuptools,
  shapely,
  source,
  versionCheckHook,
}:
buildPythonPackage {
  pname = "pygeofilter";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  # The CLI imports the optional FES dependencies even when using other parsers.
  postPatch = ''
    substituteInPlace pygeofilter/cli.py \
      --replace-fail 'from .parsers.fes.parser import parse as parse_fes' 'def parse_fes(query):
        from .parsers.fes.parser import parse
        return parse(query)'
  '';

  dependencies = [
    click
    dateparser
    lark
    pygeoif
    shapely
  ];

  nativeCheckInputs = [pytestCheckHook];

  # Optional backends and parsers need dependencies not included in this package.
  pytestFlags = [
    "--ignore=tests/backends/django"
    "--ignore=tests/backends/elasticsearch"
    "--ignore=tests/backends/opensearch"
    # This integration test needs a running local Solr instance.
    "--ignore=tests/backends/solr/test_evaluate.py"
    "--ignore=tests/backends/sqlalchemy"
    "--ignore=tests/parsers/fes"
    "--ignore=tests/test_geopandas"
    "--ignore=tests/test_sql"
  ];

  pythonImportsCheck = [
    "pygeofilter"
    "pygeofilter.cli"
  ];

  nativeInstallCheckInputs = [versionCheckHook];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";
  postInstallCheck = ''
    "$out/bin/pygeofilter" parse ecql 'population > 10'
  '';

  meta = {
    description = "Pure Python parser and backend-independent filter model for OGC standards";
    homepage = "https://github.com/geopython/pygeofilter";
    license = lib.licenses.mit;
    mainProgram = "pygeofilter";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
