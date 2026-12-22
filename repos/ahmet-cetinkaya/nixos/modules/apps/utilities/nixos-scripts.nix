{pkgs, ...}: let
  # Run through bash so the scripts work whatever file mode the flake copy gets.
  acNixApply = pkgs.writeShellScriptBin "ac-nix-apply" ''
    set -euo pipefail
    export NIXOS_CONFIG_DIR="$(getent passwd "''${SUDO_USER:-$USER}" | cut -d: -f6)/Configs/nixos"
    exec ${pkgs.bash}/bin/bash ${./../../../scripts/apply.sh} "$@"
  '';
  acNixUpdate = pkgs.writeShellScriptBin "ac-nix-update" ''
    set -euo pipefail
    export NIXOS_CONFIG_DIR="$(getent passwd "''${SUDO_USER:-$USER}" | cut -d: -f6)/Configs/nixos"
    exec ${pkgs.bash}/bin/bash ${./../../../scripts/update.sh} "$@"
  '';
  acNixCleanup = pkgs.writeShellScriptBin "ac-nix-cleanup" ''
    set -euo pipefail
    exec ${pkgs.bash}/bin/bash ${./../../../scripts/cleanup.sh} "$@"
  '';
in {
  environment.systemPackages = [acNixApply acNixUpdate acNixCleanup];
}
