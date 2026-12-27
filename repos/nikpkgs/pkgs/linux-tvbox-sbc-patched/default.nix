{ pkgs, ... }:
(pkgs.linuxPackages_testing.kernel.override (originalArgs: {
  structuredExtraConfig = (originalArgs.structuredExtraConfig or { }) // {
    # Allwinner H616 Cedar video engine (V4L2 stateless decoder).
    VIDEO_SUNXI = pkgs.lib.kernel.yes;
    VIDEO_SUNXI_CEDRUS = pkgs.lib.kernel.module;
  };

  kernelPatches = (originalArgs.kernelPatches or [ ]) ++ [
    {
      name = "brcmfmac-bcm43342";
      patch = ./bcm43342.patch;
    }
    {
      name = "h616-prcm-ppu-ana-always-on";
      patch = ./h616-prcm-ppu-ana-always-on.patch;
    }
  ] ++ builtins.map (file: {
    name = "h616-hdmi-${file}";
    patch = ./h616-hdmi/${file};
  }) [
    "01-clk-sunxi-ng-de2-fix-display-engine-3-3-definitions.patch"
    "02-clk-sunxi-ng-de2-export-register-regmap-for-de33.patch"
    "03-drm-sun4i-add-support-for-de33-csc.patch"
    "04-drm-sun4i-vi-layer-limit-formats-for-de33.patch"
    "05-drm-sun4i-reject-fractional-source-coordinates.patch"
    "06-dt-bindings-display-allwinner-add-de33-planes.patch"
    "07-drm-sun4i-add-de33-shared-plane-driver.patch"
    "08-dt-bindings-display-allwinner-split-h616-de33-layer-reg-space.patch"
    "09-drm-sun4i-switch-de33-to-split-plane-bindings.patch"
    "10-dt-bindings-display-sun4i-tcon-add-r40-tcon-lcd.patch"
    "11-dt-bindings-display-add-h616-display-engine-compatibles.patch"
    "12-drm-sun4i-add-support-for-h616-tcon-top.patch"
    "13-drm-sun4i-tcon-request-lvds-reset-as-shared.patch"
    "14-drm-sun4i-tcon-top-route-lcd-tcons-to-the-lcd-pins.patch"
    "15-drm-sun4i-tcon-add-support-for-r40-lcd.patch"
    "16-drm-sun4i-add-h616-tcon-tv-support.patch"
    "17-drm-sun4i-add-support-for-h616-hdmi-phy.patch"
    "18-drm-sun4i-add-compatible-for-h616-display-engine.patch"
    "19-arm64-dts-allwinner-h616-add-display-pipeline.patch"
    "20-arm64-dts-allwinner-h616-enable-hdmi-on-several-boards.patch"
  ];
})).overrideAttrs (old: {
  meta = (old.meta or { }) // {
    platforms = [ "aarch64-linux" ];
  };
})
