{
  lib,
  stdenv,
  fetchurl,
  pkg-config,
  gtk2,
  glibmm_2_4,
  atkmm,
  cairomm_1_0,
  pangomm_1_4,
  libsigcxx_2_0,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "gtkmm";
  version = "2.24.5";

  src = fetchurl {
    url = "mirror://gnome/sources/gtkmm/${lib.versions.majorMinor finalAttrs.version}/gtkmm-${finalAttrs.version}.tar.xz";
    hash = "sha256-BoClO3v5C05L9ETR2J5t9Bx3fgusyW6cCfxN0vX+a3I=";
  };

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    gtk2
    glibmm_2_4
    atkmm
    cairomm_1_0
    pangomm_1_4
    libsigcxx_2_0
  ];

  configureFlags = [ "--disable-documentation" ];
  doCheck = false;

  meta = {
    description = "C++ bindings for GTK 2 (compatibility package for baidunetdisk)";
    homepage = "https://gtkmm.gnome.org/";
    license = lib.licenses.lgpl2Plus;
    platforms = lib.platforms.linux;
  };
})
