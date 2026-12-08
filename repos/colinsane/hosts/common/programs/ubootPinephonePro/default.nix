{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.sane.programs.ubootPinephonePro;
  install-u-boot = pkgs.static-nix-shell.mkBash {
    pname = "install-u-boot";
    srcRoot = ./.;
    packages = {
      inherit (pkgs) coreutils;
    };
    doInstallCheck = false; # no --help option
  };
in
{
  sane.programs.ubootPinephonePro = {
    packageUnwrapped =
      pkgs.runCommand "ubootPinephonePro-program"
        {
          preferLocalBuild = true;
        }
        ''
          install -Dm644 ${pkgs.ubootPinephonePro}/idbloader.img $out/share/boot/idbloader.img
          install -Dm644 ${pkgs.ubootPinephonePro}/u-boot.itb $out/share/boot/u-boot.itb
          mkdir -p $out/bin
          ln -s ${lib.getExe install-u-boot} $out/bin/install-u-boot
        '';
    sandbox.autodetectCliPaths = "existingFile";
  };

  environment.pathsToLink = lib.mkIf cfg.enabled [
    "/share/boot"
  ];
}
