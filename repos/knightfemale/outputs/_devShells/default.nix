{
  pkgs,
}:

pkgs.mkShell {
  packages = with pkgs; [
    just
    just-lsp
    mcp-nixos
    nixd
    nixfmt
    nixfmt-tree
    rom
  ];
}
