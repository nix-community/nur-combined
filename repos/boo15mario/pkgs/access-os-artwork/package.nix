{ stdenv, lib, fetchFromGitHub }:

let
  # SUSE/Tumbleweed branding artwork, folded into this package at
  # Alek's direction (2026-12-27: "For the artwork get the ones from
  # the suse version as well").
  #
  # The SVG logos live in Boo15mario/access-os-branding; the copies
  # pinned here are byte-identical to the ones in the OBS
  # access-os-branding 1.3 tarball (home:Boo15mario:AccessOS).
  suseBranding = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-os-branding";
    rev = "6fa6181e62db0177420fc39b42e89285ec7506b7";
    hash = "sha256-BTplIuZjn9qfmRmwYGwgs9jgOif4qfgeOPazttHYknI=";
  };

  # The KDE wallpaper metadata (AccessOSdefault/metadata.json and
  # default.png.desktop) exists only inside the branding 1.3 tarball
  # kept in Boo15mario/access-os-obs, the OBS sources of record.
  obsSources = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-os-obs";
    rev = "0e180b347405ed8b252adad1db88b76adb1d0de2";
    hash = "sha256-W1IBmT2fMf9SQcp+tVLs9Ot3pY7blwKC1GKmugUeYM0=";
  };
in
stdenv.mkDerivation {
  pname = "access-os-artwork";
  version = "1.0";

  # Pinned to HEAD 8cd8f39 (2026-12-21). The two assets this package
  # already installed (wallpaper-dark.png, logo.png) are
  # byte-identical there to the previously recorded content; HEAD
  # adds exactly the four wallpapers the SUSE branding ships (also
  # byte-identical to the SUSE copies), which Alek asked to include.
  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-os-artwork";
    rev = "8cd8f3973ea30f922469cdc39fc4b8ec71944db1";
    hash = "sha256-67ZSYgR3bjhrvfpLQ0t6C5BZyD3mpRp2oDEzDQvpij8=";
  };

  installPhase = ''
    # Install all five wallpapers (the original dark wallpaper plus
    # the SUSE set: light, braille-dots, sound-rings, waveform)
    mkdir -p $out/share/backgrounds/access-os
    cp assets/wallpaper-dark.png assets/wallpaper-light.png \
      assets/wallpaper-braille-dots.png assets/wallpaper-sound-rings.png \
      assets/wallpaper-waveform.png $out/share/backgrounds/access-os/

    # Install Logo
    mkdir -p $out/share/icons/hicolor/512x512/apps
    cp assets/logo.png $out/share/icons/hicolor/512x512/apps/access-os-logo.png

    # SUSE branding SVG logos, in the layout the SUSE package uses
    mkdir -p $out/share/access-os-branding/logos
    cp ${suseBranding}/logos/access-os-logo.svg \
      ${suseBranding}/logos/access-os-icon.svg \
      $out/share/access-os-branding/logos/

    # KDE wallpaper package tree (mirrors the SUSE spec: the
    # AccessOSdefault layout is built from the wallpapers; the two
    # metadata files are extracted from the branding 1.3 tarball in
    # the OBS sources of record)
    mkdir -p $out/share/wallpapers/AccessOSdefault/contents/images
    branding_tmp=$(mktemp -d)
    tar xzf ${obsSources}/access-os-branding/access-os-branding-1.3.tar.gz \
      -C $branding_tmp \
      access-os-branding-1.3/wallpapers/AccessOSdefault/metadata.json \
      access-os-branding-1.3/wallpapers/default.png.desktop
    cp $branding_tmp/access-os-branding-1.3/wallpapers/AccessOSdefault/metadata.json \
      $out/share/wallpapers/AccessOSdefault/metadata.json
    cp $branding_tmp/access-os-branding-1.3/wallpapers/default.png.desktop \
      $out/share/wallpapers/default.png.desktop
    cp assets/wallpaper-dark.png $out/share/wallpapers/AccessOSdefault/screenshot.png
    cp assets/wallpaper-light.png $out/share/wallpapers/AccessOSdefault/contents/images/default.png
    cp assets/wallpaper-dark.png $out/share/wallpapers/AccessOSdefault/contents/images/default-dark.png
    ln -s default.png $out/share/wallpapers/AccessOSdefault/contents/images/1920x1080.png
    ln -s AccessOSdefault/contents/images/default.png $out/share/wallpapers/AccessOS.png
    ln -s AccessOS.png $out/share/wallpapers/default.png

    # Create GNOME background XML (mirrors the SUSE access-os.xml
    # entries, so all the wallpapers show up in settings)
    mkdir -p $out/share/gnome-background-properties
    cat > $out/share/gnome-background-properties/access-os.xml <<EOF
<?xml version="1.0"?>
<!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">
<wallpapers>
  <wallpaper deleted="false">
    <name>access-OS</name>
    <filename>$out/share/backgrounds/access-os/wallpaper-light.png</filename>
    <filename-dark>$out/share/backgrounds/access-os/wallpaper-dark.png</filename-dark>
    <options>zoom</options>
    <pcolor>#f5f5f4</pcolor>
    <scolor>#000000</scolor>
    <shade_type>solid</shade_type>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Access OS Sound Rings</name>
    <filename>$out/share/backgrounds/access-os/wallpaper-sound-rings.png</filename>
    <filename-dark>$out/share/backgrounds/access-os/wallpaper-sound-rings.png</filename-dark>
    <options>zoom</options>
    <pcolor>#000000</pcolor>
    <scolor>#000000</scolor>
    <shade_type>solid</shade_type>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Access OS Braille Dots</name>
    <filename>$out/share/backgrounds/access-os/wallpaper-braille-dots.png</filename>
    <filename-dark>$out/share/backgrounds/access-os/wallpaper-braille-dots.png</filename-dark>
    <options>zoom</options>
    <pcolor>#000000</pcolor>
    <scolor>#000000</scolor>
    <shade_type>solid</shade_type>
  </wallpaper>
  <wallpaper deleted="false">
    <name>Access OS Waveform</name>
    <filename>$out/share/backgrounds/access-os/wallpaper-waveform.png</filename>
    <filename-dark>$out/share/backgrounds/access-os/wallpaper-waveform.png</filename-dark>
    <options>zoom</options>
    <pcolor>#f7f5f0</pcolor>
    <scolor>#000000</scolor>
    <shade_type>solid</shade_type>
  </wallpaper>
</wallpapers>
EOF
  '' ;

  meta = with lib; {
    description = "Official branding, wallpapers, and icons for access-OS.";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
