{
  home-manager.sharedModules = [
    ({
      config,
      lib,
      pkgs,
      ...
    }: let
      vscodeConfigDir = "${config.home.homeDirectory}/Configs/vs-codium";
    in {
      home = {
        packages = [pkgs.vscode-fhs];

        # Each VS Code profile reads its own keybindings.json, and profiles are
        # created at runtime, so their links cannot be declared as files.
        activation.vscodeProfileKeybindings = lib.hm.dag.entryAfter ["writeBoundary"] ''
          profiles_dir="$HOME/.config/Code/User/profiles"
          mkdir -p "$profiles_dir"

          for profile in "$profiles_dir"/*; do
            if [ -d "$profile" ]; then
              if [ -e "$profile/keybindings.json" ] && [ ! -L "$profile/keybindings.json" ]; then
                echo "Refusing to replace non-symlink VS Code profile keybindings: $profile/keybindings.json" >&2
                exit 1
              fi

              ln -sfn "${vscodeConfigDir}/keybindings.json" "$profile/keybindings.json"
            fi
          done
        '';
      };

      xdg.configFile = {
        "Code/User/settings.json".source = config.lib.file.mkOutOfStoreSymlink "${vscodeConfigDir}/settings.json";
        "Code/User/keybindings.json".source = config.lib.file.mkOutOfStoreSymlink "${vscodeConfigDir}/keybindings.json";
      };
    })
  ];
}
