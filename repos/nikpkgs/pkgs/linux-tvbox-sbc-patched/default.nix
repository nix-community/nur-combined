{ pkgs, ... }:
(pkgs.linuxPackages_testing.kernel.override (originalArgs: {
  kernelPatches = (originalArgs.kernelPatches or [ ]) ++ [
    {
      name = "brcmfmac-bcm43342";
      patch = ./bcm43342.patch;
    }
    {
      name = "sunxi-musb-dma";
      patch = ./sunxi-musb-dma.patch;
    }
  ];
})).overrideAttrs (old: {
  meta = (old.meta or { }) // {
    platforms = [ "aarch64-linux" ];
  };
})
