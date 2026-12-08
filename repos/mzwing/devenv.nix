{
  inputs,
  pkgs,
  ...
}: let
  # Resolve source.ts imports against the nix-repin revision flake.lock pins.
  nix-repin-source = builtins.fetchTree (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.nix-repin.locked;
  nix-repin = pkgs.callPackage "${nix-repin-source}/default.nix" {};
in {
  languages.nix.enable = true;

  languages.shell.enable = true;

  languages.javascript = {
    enable = true;
    package = pkgs.nodejs_26;
  };

  files = let
    mcpServers.devenv = {
      command = "devenv";
      args = ["mcp"];
    };
  in {
    "tsconfig.ts.json".json.extends = "${nix-repin}/share/nix-repin/tsconfig.consumer.json";
    ".mcp.json".json = {inherit mcpServers;};
    ".agents/plugins/devenv/plugin.json".json.name = "devenv";
    ".agents/plugins/devenv/mcp_config.json".json = {inherit mcpServers;};
  };

  packages = with pkgs; [
    act
    actionlint
    alejandra
    just
    prettier
    ruff
    typescript
    inputs.tix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  enterTest = ''
    act --version
    actionlint -version
    alejandra --version
    bash-language-server --version
    just --version
    nixd --version
    node --version
    prettier --version
    shellcheck --version
    shfmt --version
    tsc --version
    tix --version
  '';
}
