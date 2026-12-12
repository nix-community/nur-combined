{
  pkgs,
  ...
}:

{
  imports = [
    ../modules/git.nix
  ];

  environment.systemPackages = [
    pkgs.hello
  ];

  programs.git = {
    config = {
      diff.external = null;
      # disable what has been set in ../modules/git.nix file.
      includeIf."hasconfig:remote.*.url:https://github.com/*/**".path =
        pkgs.writeText "gitconfig-includeIf" ''
          [commit]
              gpgsign = false
        '';
    };
  };

  boot.isContainer = true;
  system.stateVersion = "26.11";
}
