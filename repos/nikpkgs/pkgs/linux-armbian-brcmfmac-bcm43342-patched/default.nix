{ pkgs, ... }:
(pkgs.linux.override {
  argsOverride = rec {
    kernelPatches = (pkgs.linux.kernelPatches or [ ]) ++ [
      {
        name = "brcmfmac-bcm43342";
        patch = ./bcm43342.patch;
      }
    ];
  };
}).overrideAttrs (old: {
  meta = (old.meta or {}) // {
    platforms = [ "aarch64-linux" ];
  };
})
