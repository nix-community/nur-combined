{
  pkgs,
  home-manager,
  modules,
}:
let
  inherit (pkgs) lib;
  repo = import ../. { inherit pkgs; };
  evaluate =
    imports: settings:
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = imports ++ [
        {
          home = {
            username = "example";
            homeDirectory = "/home/example";
            stateVersion = "26.11";
          };
        }
        settings
      ];
    }).config;

  single = lib.mapAttrs (_: module: evaluate [ module ] { }) modules;
  all = evaluate (lib.attrValues modules) { };
  standalone = evaluate [ modules.nem ] {
    programs.nem = {
      enable = true;
      ui = "tui";
      progress = "dynamic";
    };
  };
  custom =
    evaluate
      (with modules; [
        git
        cli
        nix
        nem
        binary
      ])
      {
        programs = {
          git = {
            enable = true;
            settings.core.pager = "less";
          };
          delta.options.line-numbers = true;
          zsh = {
            enable = true;
            plugins = [
              {
                name = "forgit";
                src = pkgs.zsh-forgit;
              }
            ];
          };
          navi.settings = {
            cheats.paths = [ "/example/cheats" ];
            style.tag.color = "blue";
          };
          command-not-found.enable = true;
          nix-index.enableFishIntegration = false;
          nem.enable = false;
        };
        crowcat.toolchains.binary = {
          softwareRendering = true;
          managePlugins = false;
        };
        xdg.dataFile."radare2/plugins/libcore_pdd.so".source = ./home-manager.nix;
      };
  integrations =
    evaluate
      (with modules; [
        git
        cli
      ])
      {
        programs = {
          git.enable = true;
          zsh.enable = true;
          delta.enableGitIntegration = true;
        };
        crowcat.toolchains.git.enableForgitIntegration = true;
      };
  has = config: pkg: builtins.elem pkg config.home.packages;
  # Force the full activation derivation, including Home Manager assertions.
  valid = config: builtins.isString config.home.activationPackage.drvPath;
in
{
  activation = all.home.activationPackage;
  nemActivation = standalone.home.activationPackage;
  evaluation =
    assert lib.all valid (
      lib.attrValues single
      ++ [
        all
        standalone
        custom
        integrations
      ]
    );
    assert !single.nem.programs.nem.enable;
    assert standalone.home.sessionVariables.NEM_UI == "tui";
    assert standalone.home.sessionVariables.NEM_PROGRESS == "dynamic";
    assert has standalone repo.nem;
    assert single.nix.programs.nem.enable && has single.nix repo.nem;
    assert all.programs.nem.enable && all.home.sessionVariables.NEM_UI == "cli";
    assert !custom.programs.nem.enable && !(has custom repo.nem);
    assert has single.development repo.jscpd;
    assert !single.git.programs.git.enable && !single.git.programs.zsh.enable;
    assert !custom.programs.delta.enableGitIntegration;
    assert custom.programs.git.settings.core.pager == "less";
    assert custom.programs.delta.options.line-numbers;
    assert (map (p: p.name) custom.programs.zsh.plugins) == [ "forgit" ];
    assert (map (p: p.name) integrations.programs.zsh.plugins) == [ "forgit" ];
    assert integrations.programs.zsh.sessionVariables.FORGIT_NO_ALIASES == "1";
    assert custom.programs.navi.settings.cheats.paths == [ "/example/cheats" ];
    assert custom.programs.navi.settings.style.tag.color == "blue";
    assert !custom.programs.nix-index.enableBashIntegration;
    assert !custom.programs.nix-index.enableZshIntegration;
    assert !custom.programs.nix-index.enableFishIntegration;
    assert has single.binary pkgs.imhex;
    assert !(has custom pkgs.imhex);
    assert lib.any (p: p.name == "imhex-software") custom.home.packages;
    assert custom.xdg.dataFile."radare2/plugins/libcore_pdd.so".source == ./home-manager.nix;
    assert lib.hasPrefix "${repo.r2ghidra}/" (
      toString all.xdg.dataFile."radare2/plugins/r2ghidra_sleigh".source
    );
    pkgs.runCommand "home-manager-evaluation" { } "touch $out";
}
