{
  nixosConfigurations = {
    HP-Envy = import ../systems/HP-Envy/system.nix;
    HP-ZBook = import ../systems/HP-ZBook/system.nix;
    MacBook-Pro-NixOS = import ../systems/MacBook-Pro/system.nix;
    MacMini-Intel-NixOS = import ../systems/MacMini-Intel/system.nix;
    framework = import ../systems/framework/system.nix;
    nas = import ../systems/nas/system.nix;
    oracle-cloud-nixos = import ../systems/oracle-cloud/system.nix;
    PineBook-Pro = import ../systems/PineBook-Pro/system.nix;
    pixel10a = import ../systems/pixel10a/system.nix;
    Protectli = import ../systems/Protectli/system.nix;
    router = import ../systems/router/system.nix;
    rpi4b4a = import ../systems/rpi4b4a/system.nix;
    rpi4b8a = import ../systems/rpi4b8a/system.nix;
    rpi4b8b = import ../systems/rpi4b8b/system.nix;
    rpi4b8c = import ../systems/rpi4b8c/system.nix;
    steamdeck-nixos = import ../systems/steamdeck/system.nix;
    Thinkpad = import ../systems/Thinkpad/system.nix;
    utm = import ../systems/utm/system.nix;
    wsl = import ../systems/wsl/system.nix;
  };

  darwinConfigurations = {
    MacBook-Pro = import ./darwin/MacBook-Pro;
    MacMini-M1 = import ./darwin/MacMini-M1;
  };

  homeConfigurations = {
    "deck@steamdeck" = import ./home/steamdeck;
    "droid@debian" = import ./home/pixel10a;
  };
}
