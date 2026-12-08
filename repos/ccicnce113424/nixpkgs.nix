{ inputs, ... }:
{
  perSystem =
    { system, ... }:
    {
      imports = [ (inputs.nixpkgs + "/nixos/modules/misc/nixpkgs.nix") ];
      nixpkgs = {
        hostPlatform = system;
        overlays = [ ];
        config.allowUnfree = true;
      };
    };
}
