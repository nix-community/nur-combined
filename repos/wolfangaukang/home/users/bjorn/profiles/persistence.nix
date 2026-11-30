{
  config,
  inputs,
  lib,
  ...
}:

let
  generatePaths = prefix: pathsList: map (dir: "${prefix}/${dir}") pathsList;
  persistence_file = lib.importJSON "${inputs.self}/home/users/bjorn/misc/persistence.json";
  directories = persistence_file.directories;
  files = persistence_file.files;
in
{
  home.persistence."/mnt/persist" = {
    directories =
      directories."base"."common"
      ++ (generatePaths ".config/" directories."config"."common")
      ++ (lib.optionals config.personaj.work.simplerisk.enable (
        directories."base"."work" ++ (generatePaths ".config/" directories."config"."work")
      ));
    files =
      files."base"."common"
      ++ (generatePaths ".config/" files."config"."common")
      ++ (lib.optionals config.personaj.work.simplerisk.enable files."base"."work");
  };
}
