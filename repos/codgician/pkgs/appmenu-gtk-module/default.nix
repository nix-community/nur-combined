{
  lib,
  stdenv,
  fetchFromGitLab,
  meson,
  ninja,
  pkg-config,
  glib,
  gtk3,
  gdk-pixbuf,
  gobject-introspection,
  vala,
  wayland-scanner,
  wrapGAppsHook3,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "appmenu-gtk-module";
  version = "26.12.1";

  src = fetchFromGitLab {
    owner = "vala-panel-project";
    repo = "vala-panel-appmenu";
    tag = finalAttrs.version;
    hash = "sha256-3K1yWGT66V78WflG/R1r7fVP6wO0lJO3Y85+FzX0cls=";
  };

  sourceRoot = "source/subprojects/appmenu-gtk-module";

  # The module's Meson build uses appmenu-glib-translator as a fallback
  # subproject, which is a sibling in the upstream repository.
  preConfigure = ''
    mkdir -p subprojects
    ln -s ../../appmenu-glib-translator subprojects/appmenu-glib-translator
  '';

  # Fix gtk3 module target dir. Proper upstream solution should be using define_variable.
  env.PKG_CONFIG_GTK__3_0_LIBDIR = "${placeholder "out"}/lib";

  mesonFlags = [
    (lib.mesonOption "gtk" "3")
  ];

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    glib # glib-compile-schemas + setup hook for gsettings install dir
    gobject-introspection
    vala
    wayland-scanner
    wrapGAppsHook3
  ];

  buildInputs = [
    gtk3
    gdk-pixbuf
  ];

  # Some releases install a gschema XML but do not compile it; newer releases
  # may not ship schemas at all.
  postInstall = ''
    if [ -d "$out/share/glib-2.0/schemas" ]; then
      glib-compile-schemas "$out/share/glib-2.0/schemas"
    fi
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "GTK module that exports application menus over DBusMenu";
    homepage = "https://gitlab.com/vala-panel-project/vala-panel-appmenu/-/tree/${finalAttrs.version}/subprojects/appmenu-gtk-module";
    license = lib.licenses.lgpl3Plus;
    maintainers = with lib.maintainers; [ codgician ];
    platforms = lib.platforms.linux;
  };
})
