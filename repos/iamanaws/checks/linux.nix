{ pkgs, self }:
let
  inherit (pkgs) lib;
  inherit (self.nixosConfigurations.alpha) config;
  wireless = config.sops.secrets.wireless;
  profiles = config.systemd.services.NetworkManager-ensure-profiles.serviceConfig;
  firewall = config.networking.firewall;
  goliath = self.nixosConfigurations.goliath.config;
  guest = self.nixosConfigurations.pwnbox;
  desktop = self.homeConfigurations."iamanaws@pwnbox".config;
in
# Alpha is an ARM system, so the x86 runner also evaluates it here.
assert builtins.seq config.system.build.toplevel.drvPath true;
# Keep credentials out of the image and DNS/DHCP scoped to the recovery interface.
assert lib.elem wireless.path profiles.EnvironmentFile;
assert wireless.mode == "0400" && profiles.UMask == "0177";
assert (config.virtualisation.vmVariant.sops.secrets or { }) == { };
assert firewall.filterForward && firewall.allowedUDPPorts == [ ];
assert firewall.allowedTCPPorts == config.services.openssh.ports;
assert lib.elem 67 firewall.interfaces.wlan0.allowedUDPPorts;

# Check the real hardened gaming host and the older Home Manager guest profile.
assert goliath.programs.steam.enable && !goliath.nix-mineral.kernel-modules.disable.joydev;
assert desktop.xdg.configFile ? "hypr/hyprland.lua";
assert
  desktop.wayland.windowManager.hyprland.settings.codeEditor._var == lib.getExe guest.pkgs.zed-editor;
pkgs.runCommand "linux" { } "touch $out"
