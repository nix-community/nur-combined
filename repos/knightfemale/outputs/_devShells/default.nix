{
  pkgs,
}:

pkgs.mkShell {
  packages = with pkgs; [
    just
    just-lsp
    nixd
    nixfmt
    nixfmt-tree
    rom
  ];
}
