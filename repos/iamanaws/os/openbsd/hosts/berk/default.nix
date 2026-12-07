{
  lib,
  pkgs,
  nixports,
  modules,
  userKeys,
  ...
}:
{
  imports = [
    ./hardware.nix
    modules.ssh.client
    modules.ssh.server
  ];
  console.keyMap = "la";

  nix.settings = {
    substituters = [ "https://nixports.cachix.org" ];
    trusted-public-keys = [ "nixports.cachix.org-1:/2aZhBpQi9ciwElLQ0qAeyDNV/Y09qY2rL6LrNIQKm4=" ];
    trusted-users = [ "@wheel" ];
  };

  programs.ksh.interactiveShellInit = ''
    set -A complete_doas_1
    _path="$PATH:" _seen=/ _i=0
    while [[ -n $_path ]]; do
      _dir=''${_path%%:*}
      _path=''${_path#*:}
      for _file in "''${_dir:-.}"/*; do
        _name=''${_file##*/}
        [[ -f $_file && -x $_file && $_seen != *"/$_name/"* ]] || continue
        complete_doas_1[_i++]=$_name
        _seen=$_seen$_name/
      done
    done
    unset _path _seen _i _dir _file _name
  '';

  services.resolvd.enable = true;
  services.openssh.settings.AllowUsers = [ "iamanaws" ];

  users.users = {
    iamanaws.openssh.authorizedKeys.keys = [ userKeys.archimedes.iamanaws ];
    fish.description = "Resident package tester";

    root.initialHashedPassword = lib.mkForce "*";
    root.hashedPasswordFile = builtins.toFile "locked-password" "*\n";
  };

  security.doas.extraRules = [
    {
      users = [ "iamanaws" ];
      persist = true;
      setEnv = [ "-SSH_AUTH_SOCK" ];
    }
  ];

  environment.systemPackages =
    (with pkgs; [
      hello
      jq
    ])
    ++ (with pkgs.openbsd; [
      hexdump
      kbd
      whereis
    ])
    ++ (with nixports; [
      neofetch
    ]);
}
