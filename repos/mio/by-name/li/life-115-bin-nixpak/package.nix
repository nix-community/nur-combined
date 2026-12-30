{
  lib,
  inputs,
  nixpkgs_pkgs,
  life-115-bin,
}:

let
  mkNixPak = inputs.nixpak.lib.nixpak {
    lib = nixpkgs_pkgs.lib;
    pkgs = nixpkgs_pkgs;
  };

  nixpak = mkNixPak {
    config = { sloth, ... }: {
      app.package = life-115-bin;
      flatpak.appId = "com.115.Life";
      flatpak.desktopFile = "life115.desktop";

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
  pname = "life-115-bin-nixpak";
  meta = (old.meta or { }) // {
    description = "115 Life desktop cloud client (NixPak sandbox)";
    homepage = "https://115.com";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "115-life";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
