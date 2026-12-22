{pkgs, ...}: {
  nixpkgs.config.allowUnfree = true;

  environment = {
    systemPackages = with pkgs; [
      icu
      libnotify
    ];

    # Expose pkg-config metadata of the GTK/GLib stack to build systems (Flutter
    # Linux builds among them). A session variable, unlike extraInit, also
    # reaches graphical sessions, so IDEs started from the desktop see it.
    sessionVariables.PKG_CONFIG_PATH = pkgs.lib.makeSearchPath "lib/pkgconfig" [
      pkgs.gtk3.dev
      pkgs.glib.dev
      pkgs.pango.dev
      pkgs.cairo.dev
      pkgs.gdk-pixbuf.dev
      pkgs.atk.dev
      pkgs.at-spi2-atk.dev
      pkgs.harfbuzz.dev
      pkgs.libsecret.dev
    ];

    # pathsToLink merges .dev outputs into environment so pkg-config and C headers are discoverable.
    pathsToLink = ["/lib/pkgconfig" "/include"];
  };

  # Let dynamically linked binaries outside the Nix store find these shared libraries.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      gtk3
      glib
      pango
      cairo
      gdk-pixbuf
      atk
      at-spi2-atk
      harfbuzz
      libglvnd
      mesa
      libsecret
      libwebp
      jsoncpp
      libuuid
      libxkbcommon
      expat
      libgcrypt
      libgpg-error
      lz4
      sqlite
      stdenv.cc.cc
      zlib
      icu
    ];
  };
}
