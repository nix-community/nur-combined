{
  mySources,
  python3,
  lib,
}:

with python3.pkgs;

buildPythonPackage {
  inherit (mySources.tree-sitter-autoconf) pname version src;
  format = "pyproject";
  disabled = pythonOlder "3.10";
  propagatedBuildInputs = [
    tree-sitter
  ];
  nativeBuildInputs = [
    setuptools
  ];
  dontUseCmakeConfigure = true;

  meta = with lib; {
    homepage = "https://tree-sitter-autoconf.readthedocs.io";
    description = "autoconf grammar for tree-sitter";
    license = licenses.gpl3;
    maintainers = with maintainers; [ Freed-Wu ];
    platforms = platforms.unix;
  };
}
