{
  config,
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf config.programs.opencode.enable {
    programs.opencode.settings = {
      plugin = [
        "superpowers@git+https://github.com/obra/superpowers.git"
      ];

      permission = {
        external_directory = {
          "${config.home.homeDirectory}/.config/opencode/**" = "allow";
          "${config.home.homeDirectory}/.local/share/opencode/**" = "allow";
          "${config.home.homeDirectory}/.cargo/**" = "allow";
          "${config.home.homeDirectory}/Code/**" = "allow";
          "${config.home.homeDirectory}/Clone/**" = "allow";
          "${config.home.homeDirectory}/nixcfg/**" = "allow";
          "/nix/**" = "allow";
          "/tmp/**" = "allow";
        };
      };

      mcp = {
        nixos = {
          # Built via callPackage with fastmcp checks skipped (see pi.nix).
          command = [
            (lib.getExe (
              pkgs.callPackage "${pkgs.path}/pkgs/by-name/mc/mcp-nixos/package.nix" {
                python3Packages = pkgs.python3Packages.overrideScope (
                  pyfinal: pyprev: {
                    fastmcp = pyprev.fastmcp.overrideAttrs (_: {
                      doCheck = false;
                      doInstallCheck = false;
                    });
                  }
                );
              }
            ))
          ];
          enabled = true;
          type = "local";
        };
        chrome-devtools = {
          command = [
            "npx"
            "-y"
            "chrome-devtools-mcp@latest"
          ];
          enabled = true;
          type = "local";
        };
      };
    };
  };
}
