{
  allInputs,
  config,
  lib,
  mkCommon,
  vacuRoot,
  ...
}:
let
  hosts = {
    # keep-sorted start block=yes
    compute-deck = {
      aliases = [ "cd" ];
      inp = [
        "jovian"
        "home-manager"
        "disko"
        "padtype"
      ];
      unstable = true;
      # jovian puts in overlays via module
      readOnlyPkgs = false;
    };
    fw.inp = [
      "linux-passkey"
      "nixos-hardware"
      "sops-nix"
      "tf2-nix"
      "javi-wallpapers"
    ];
    liam.inp = [ "sops-nix" ];
    pbxvm = {
      inp = [ "sops-nix" ];
      aliases = [ "pbx" ];
    };
    prophecy = {
      inp = [
        "impermanence"
        "sops-nix"
        "disko"
        "declarative-jellyfin"
        "nix-minecraft"
      ];
      aliases = [ "prop" ];
    };
    quasar2.inp = [ "sops-nix" ];
    ripper = { };
    savm = {
      unstable = true;
    };
    shel-installer-iso = {
      module = /${vacuRoot}/hosts/installer/iso.nix;
      readOnlyPkgs = false;
    };
    shel-installer-pxe = {
      module = /${vacuRoot}/hosts/installer/pxe.nix;
      readOnlyPkgs = false;
      aliases = [
        "pxe"
        "pxe-build"
        "pxe-toplevel"
      ];
    };
    solis.inp = [
      "disko"
      "impermanence"
      "sops-nix"
    ];
    vacu-agent-vm = {
      aliases = [
        "vavm"
        "agent-vm"
        "agent"
      ];
      inp = [ "sops-nix" ];
      unstable = true;
    };

    # keep-sorted end
  };

  topLevelOf =
    hostName:
    let
      thisHostConfig = config.flake.nixosConfigurations.${hostName}.config;
    in
    thisHostConfig.system.build.toplevel // { config = thisHostConfig; };
in
{
  config.flake.nixosConfigurations = builtins.mapAttrs (
    name:
    {
      unstable ? false,
      module ? /${vacuRoot}/hosts/${name},
      system ? "x86_64-linux",
      inp ? [ ],
      readOnlyPkgs ? true,
      aliases ? [ ],
    }:
    let
      whichPkgs = if unstable then allInputs.nixpkgs-unstable else allInputs.nixpkgs;
      common = mkCommon {
        inherit unstable inp system;
        vacuModuleType = "nixos";
      };
    in
    whichPkgs.lib.nixosSystem {
      inherit (common) specialArgs;
      modules = [
        { nixpkgs.pkgs = common.pkgs; }
        /${vacuRoot}/common
        module
      ]
      ++ lib.optional readOnlyPkgs whichPkgs.nixosModules.readOnlyPkgs;
    }
  ) hosts;

  config.vacuBuilds = lib.mkMerge [
    (builtins.mapAttrs (
      name:
      {
        system ? "x86_64-linux",
        aliases ? [ ],
        ...
      }:
      {
        primarySystem = system;
        multiSystem = false;
        derivations.${system} = topLevelOf name;
        inherit aliases;
      }
    ) hosts)
    {
      iso = {
        primarySystem = "x86_64-linux";
        multiSystem = false;
        derivations.x86_64-linux =
          let
            isoConfig = config.flake.nixosConfigurations.shel-installer-iso.config;
          in
          isoConfig.system.build.isoImage // { config = isoConfig; };
      };
    }
  ];
}
