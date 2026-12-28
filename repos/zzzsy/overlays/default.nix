{ infuse }:
final: prev:
infuse prev {
  # niri.__output.patches.__append = [
  #   ../patches/1.patch
  # ];

  sing-box.__output = finalAttrs: _: {
    version = "1.15.0-beta.6";
    src = final.fetchFromGitHub {
      owner = "SagerNet";
      repo = "sing-box";
      tag = "v${finalAttrs.version}";
      hash = "sha256-Ip5U1YA9iCdkSCNmJDlhc6LooNEf0C2hUcZ+Wi4S5Po=";
    };
    vendorHash = "sha256-oKdWdaGDSC57JXlOAqc7kHuy/hK4239iKqJHIUpgq4s=";
    # 1.15 assumes root. Keep the non-root units and DNS policies for NixOS's sing-box user.
    preInstall = ''
      install -m644 ${prev.sing-box.src}/release/config/sing-box{.service,@.service,.rules,-split-dns.xml} release/config/
    '';
  };

  xdg-desktop-portal-gtk.__input.gnome-desktop.__assign = null;
  xdg-desktop-portal-gtk.__input.gsettings-desktop-schemas.__assign = null;
  xdg-desktop-portal-gtk.__output.mesonFlags.__append = [ (prev.lib.mesonEnable "wallpaper" false) ];

  qt6Packages.__inputs = {
    fcitx5-with-addons.__input.libsForQt5.fcitx5-qt.__assign = null;
    fcitx5-configtool.__input.kcmSupport.__assign = false;
    fcitx5-chinese-addons = {
      __input.qtwebengine.__assign = null;
      __output.cmakeFlags.__append = [
        (prev.lib.cmakeBool "ENABLE_BROWSER" false)
      ];
    };
  };
}
