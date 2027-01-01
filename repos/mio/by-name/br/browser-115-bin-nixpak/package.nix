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
        bind.rw = [
          (sloth.mkdir sloth.appConfigDir)
          (sloth.mkdir sloth.appCacheDir)
          (sloth.mkdir sloth.appDataDir)
          (sloth.mkdir (sloth.concat' sloth.xdgConfigHome "/115Browser"))
          (sloth.mkdir (sloth.concat' sloth.xdgCacheHome "/115Browser"))
          (sloth.mkdir sloth.xdgDownloadDir)
        ];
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
let
  pkg = nixpak.config.env.overrideAttrs (old: {
    pname = "browser-115-bin-nixpak";
    name = "browser-115-bin-nixpak-${browser-115-bin.version}";
    version = browser-115-bin.version;
    passthru = (old.passthru or { }) // {
      tests.nixos = nixpkgs_pkgs.testers.runNixOSTest (
        import ./test.nix {
          browser-115-bin-nixpak = pkg;
          nixpkgsPath = nixpkgs_pkgs.path;
        }
      );
    };
    meta = (old.meta or { }) // {
      description = "115 Browser (NixPak sandbox)";
      homepage = "https://115.com/product_browser";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      mainProgram = "115-browser";
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    };
  });
in
pkg
