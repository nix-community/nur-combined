{
  mySources,
  python3,
  lib,
  tree-sitter-autoconf,
  lsp-tree-sitter,
}:

with python3.pkgs;

buildPythonPackage {
  inherit (mySources.autotools-language-server) pname version src;
  format = "pyproject";
  disabled = pythonOlder "3.11";
  propagatedBuildInputs = [
    lsp-tree-sitter
    tree-sitter-autoconf
  ];
  nativeBuildInputs = [
    uv-build
  ];
  pythonImportsCheck = [
    "autotools_language_server"
  ];

  meta = with lib; {
    homepage = "https://lsp-tree-sitter.readthedocs.io/en/latest/examples/autotools-language-server/README.html";
    description = "autoconf language server";
    license = licenses.gpl3;
    maintainers = with maintainers; [ Freed-Wu ];
    platforms = platforms.unix;
  };
}
