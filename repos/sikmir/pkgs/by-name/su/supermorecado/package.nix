{
  lib,
  fetchFromGitHub,
  python3Packages,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "supermorecado";
  version = "0.2.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "developmentseed";
    repo = "supermorecado";
    tag = finalAttrs.version;
    hash = "sha256-DwFXUSl/3Y8UHS1EN5OdQL84wbUaK/9sN0Vju10zsCc=";
  };

  build-system = with python3Packages; [
    hatchling
    hatch-fancy-pypi-readme
  ];

  dependencies = with python3Packages; [
    morecantile
    rasterio
  ];

  nativeCheckInputs = with python3Packages; [ pytestCheckHook ];

  disabledTests = [
    "test_burn_tile_center_point_roundtrip"
    "test_burn_tile_center_lines_roundtrip"
    "test_burn_cli_tile_shape"
    "test_burn_cli"
  ];

  meta = {
    description = "Extend the functionality of morecantile with additional commands";
    homepage = "https://github.com/developmentseed/supermorecado";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.sikmir ];
  };
})
