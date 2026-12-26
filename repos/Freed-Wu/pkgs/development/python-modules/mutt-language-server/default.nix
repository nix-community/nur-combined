{
  mySources,
  python3,
  lib,
  lsp-tree-sitter,
  tree-sitter-muttrc,
}:

with python3.pkgs;

buildPythonPackage {
  inherit (mySources.mutt-language-server) pname version src;
  format = "pyproject";
  disabled = pythonOlder "3.10";
  propagatedBuildInputs = [
    lsp-tree-sitter
    tree-sitter-muttrc
  ];
  nativeBuildInputs = [
    uv-build
  ];
  pythonImportsCheck = [
    "mutt_language_server"
  ];

  meta = with lib; {
    homepage = "https://lsp-tree-sitter.readthedocs.io/en/latest/examples/mutt-language-server/README.html";
    description = "mutt/neomutt's language server";
    license = licenses.gpl3;
    maintainers = with maintainers; [ Freed-Wu ];
    platforms = platforms.unix;
  };
}
