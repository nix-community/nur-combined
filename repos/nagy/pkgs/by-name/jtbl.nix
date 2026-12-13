{
  lib,
  python3,
  fetchPypi,
}:

python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "jtbl";
  version = "1.6.0";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-feDLCOuys6Blgimo7dQgTGlEy9nj4EckqeojWmHBFaU=";
  };

  propagatedBuildInputs = [
    python3.pkgs.setuptools
    python3.pkgs.tabulate
  ];

  pythonImportsCheck = [ "jtbl" ];

  meta = {
    description = "Simple CLI tool to print JSON and JSON Lines data as a table in the terminal";
    homepage = "https://github.com/kellyjonbrazil/jtbl";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "jtbl";
  };
})
