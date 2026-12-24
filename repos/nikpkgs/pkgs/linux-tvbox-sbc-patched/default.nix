{ pkgs, ... }:
(pkgs.linuxPackages_testing.kernel.override (originalArgs: {
  kernelPatches = (originalArgs.kernelPatches or [ ]) ++ [
    {
      name = "brcmfmac-bcm43342";
      patch = ./bcm43342.patch;
    }
  ];
})).overrideAttrs (old: {
  meta = (old.meta or { }) // {
    platforms = [ "aarch64-linux" ];
  };
})
