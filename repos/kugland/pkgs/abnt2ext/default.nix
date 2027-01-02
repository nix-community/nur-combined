{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  kbd,
  libxkbcommon,
}:
# The layout and the console maps. The modules of the same name set them up.
stdenvNoCC.mkDerivation {
  pname = "abnt2ext";
  version = "3.4.0";

  src = fetchFromGitHub {
    owner = "kugland";
    repo = "abnt2ext";
    rev = "74c2709c4f4e8515337f76428be04f93b51b613d";
    hash = "sha256-MmDLLDzdhxJ4kLRjzW38945LbNejEQi7c8+/uWaRnHs=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm444 -t $out/share/X11/xkb/symbols abnt2ext
    install -Dm444 -t $out/share/keymaps/i386/qwerty abnt2ext.map

    # Caps Lock as Control. The last binding of a key wins. This is a copy, not
    # an include, because NixOS copies only the map in use to the initrd.
    { cat abnt2ext.map; echo "keycode 58 = Control"; } > abnt2ext-caps-ctrl.map
    install -Dm444 -t $out/share/keymaps/i386/qwerty abnt2ext-caps-ctrl.map

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [
    kbd
    libxkbcommon
  ];
  installCheckPhase = ''
    runHook preInstallCheck

    for map in $out/share/keymaps/i386/qwerty/*.map; do
      loadkeys -u -b "$map" > "$(basename "$map").bin"
    done
    if cmp -s abnt2ext.map.bin abnt2ext-caps-ctrl.map.bin; then
      echo "Caps Lock is the same in both console maps"
      exit 1
    fi

    # As in ~/.config/xkb
    ln -s $out/share/X11/xkb xkb
    XDG_CONFIG_HOME=$PWD xkbcli compile-keymap --layout abnt2ext > /dev/null

    runHook postInstallCheck
  '';

  meta = {
    description = "Extended version of the Brazilian ABNT2 keyboard layout";
    homepage = "https://github.com/kugland/abnt2ext";
    license = lib.licenses.gpl2Plus;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.linux;
  };
}
