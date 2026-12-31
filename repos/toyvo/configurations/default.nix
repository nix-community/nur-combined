let
  scan =
    dir: entryFile:
    builtins.listToAttrs (
      builtins.concatMap (
        name:
        if builtins.pathExists (dir + "/${name}/${entryFile}") then
          [
            {
              inherit name;
              value = import (dir + "/${name}/${entryFile}");
            }
          ]
        else
          [ ]
      ) (builtins.attrNames (builtins.readDir dir))
    );
in
{
  nixosConfigurations = scan ../systems "system.nix";
  darwinConfigurations = scan ./darwin "default.nix";
  homeConfigurations = scan ./home "default.nix";
}
