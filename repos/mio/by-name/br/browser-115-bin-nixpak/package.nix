{
  lib,
  inputs,
  nixpkgs_pkgs,
  browser-115-bin,
}:

let
  mkNixPak = inputs.nixpak.lib.nixpak {
    lib = nixpkgs_pkgs.lib;
    pkgs = nixpkgs_pkgs;
  };

  nixpak = mkNixPak {
    config = { sloth, ... }: {
      app.package = browser-115-bin;
      flatpak.appId = "com.115.Browser";
      flatpak.desktopFile = "115Browser.desktop";

      gpu.enable = true;
      fonts.enable = true;
      timeZone.enable = true;
      etc.sslCertificates.enable = true;

      bubblewrap = {
        bind.rw = [ sloth.homeDir ];
        sockets = {
          x11 = true;
          wayland = true;
          pulse = true;
          pipewire = true;
        };
      };

      dbus.policies = {
        "org.freedesktop.DBus" = "talk";
        "org.freedesktop.portal.Desktop" = "talk";
        "org.freedesktop.Notifications" = "talk";
        "org.freedesktop.secrets" = "talk";
        "org.gtk.vfs" = "talk";
        "org.gtk.vfs.*" = "talk";
        "org.a11y.Bus" = "talk";
      };
      dbus.system.policies = {
        "org.freedesktop.login1" = "talk";
        "org.freedesktop.NetworkManager" = "talk";
      };
    };
  };
in
nixpak.config.env.overrideAttrs (old: {
  pname = "browser-115-bin-nixpak";
  meta = (old.meta or { }) // {
    description = "115 Browser (NixPak sandbox)";
    homepage = "https://115.com/product_browser";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "115-browser";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
