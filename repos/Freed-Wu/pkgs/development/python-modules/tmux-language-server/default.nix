{
  mySources,
  python3,
  lib,
  lsp-tree-sitter,
  tree-sitter-tmux,
}:

with python3.pkgs;

buildPythonPackage {
  inherit (mySources.tmux-language-server) pname version src;
  format = "pyproject";
  disabled = pythonOlder "3.10";
  propagatedBuildInputs = [
    lsp-tree-sitter
    tree-sitter-tmux
  ];
  nativeBuildInputs = [
    uv-build
  ];
  pythonImportsCheck = [
    "tmux_language_server"
  ];

  meta = with lib; {
    homepage = "https://lsp-tree-sitter.readthedocs.io/en/latest/examples/tmux-language-server/README.html";
    description = "tmux's language server";
    license = licenses.gpl3;
    maintainers = with maintainers; [ Freed-Wu ];
    platforms = platforms.unix;
  };
}
