{
  inputs,
  lib,
  flakeRoot,
  ...
}:
let
  config = inputs.self.nixosConfigurations.daedalus.config;
  hasPasswordSecret = builtins.pathExists (flakeRoot + "/secrets/daedalus/passwd");
in
if hasPasswordSecret then
  assert config.sops.secrets.passwd.neededForUsers;
  assert config.users.users.iamanaws.hashedPasswordFile == config.sops.secrets.passwd.path;
  assert lib.elem "setupSecretsForUsers" config.system.activationScripts.users.deps;
  true
else
  assert config.users.users.iamanaws.hashedPasswordFile == null;
  true
