{
  buildPythonPackage,
  flit-core,
  gettext,
  lib,
  pyexiv2,
  pytest-datafiles,
  pytestCheckHook,
  python-dateutil,
  pytz,
  rtree,
  source,
  timezonefinder,
  typer,
  types-python-dateutil,
  types-pytz,
  xmltodict,
}:
buildPythonPackage {
  pname = "geopic-tag-reader";
  inherit (source) version src;
  pyproject = true;

  build-system = [flit-core];

  nativeBuildInputs = [gettext];

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail '"flit_core ~= 3.8,<4"' '"flit_core >= 3.8"'

    for po in geopic_tag_reader/translations/*/LC_MESSAGES/*.po; do
      msgfmt "$po" -o "''${po%.po}.mo"
    done
  '';

  dependencies = [
    pyexiv2
    types-python-dateutil
    types-pytz
    python-dateutil
    pytz
    rtree
    timezonefinder
    typer
    xmltodict
  ];

  # nixpkgs versions differ from upstream's pins, including the write-exif extra.
  pythonRelaxDeps = [
    "pyexiv2"
    "python-dateutil"
    "timezonefinder"
  ];

  nativeCheckInputs = [
    pytest-datafiles
    pytestCheckHook
  ];

  pythonImportsCheck = ["geopic_tag_reader"];

  meta = {
    description = "Python library to read and write metadata in geolocated pictures";
    homepage = "https://gitlab.com/panoramax/server/geo-picture-tag-reader";
    license = lib.licenses.mit;
    mainProgram = "geopic-tag-reader";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
