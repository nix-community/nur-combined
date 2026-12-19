{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  qt6,
  quickshell,
  psmisc,
  systemd,
  coreutils,
  defaultTheme ? "windows_7",
  themeOptions ? { },
}:

let
  opt = name: themeOptions.${name} or { };
  terraria = opt "terraria";
  genshin = opt "Genshin";
  clockworkOrbital = (opt "clockwork").orbital or { };
  clockworkTape = (opt "clockwork").tape or { };
  osu = opt "osu";
  osumania = opt "osumania";
  sed = file: pat: ''
    if [ -f "${file}" ]; then sed -i "${pat}" "${file}"; fi
  '';
  confEdits = ''
    ${lib.optionalString (terraria ? backgroundMode) (
      sed "themes/terraria/theme.conf" "s/^background_mode=.*/background_mode=${terraria.backgroundMode}/"
    )}
    ${lib.optionalString (terraria ? backgroundIndex) (
      sed "themes/terraria/theme.conf"
        "s/^background_index=.*/background_index=${toString terraria.backgroundIndex}/"
    )}
    ${lib.optionalString (genshin ? backgroundMode) (
      sed "themes/Genshin/theme.conf" "s/^background_mode=.*/background_mode=${genshin.backgroundMode}/"
    )}
    ${lib.optionalString (genshin ? backgroundIndex) (
      sed "themes/Genshin/theme.conf"
        "s/^background_index=.*/background_index=${toString genshin.backgroundIndex}/"
    )}
    ${lib.optionalString (clockworkOrbital ? themeMode) (
      sed "themes/clockwork/orbital/theme.conf" "s/^themeMode=.*/themeMode=${clockworkOrbital.themeMode}/"
    )}
    ${lib.optionalString (clockworkOrbital ? enableWindup) (
      sed "themes/clockwork/orbital/theme.conf"
        "s/^enableWindup=.*/enableWindup=${if clockworkOrbital.enableWindup then "true" else "false"}/"
    )}
    ${lib.optionalString (clockworkTape ? themeMode) (
      sed "themes/clockwork/tape/theme.conf" "s/^themeMode=.*/themeMode=${clockworkTape.themeMode}/"
    )}
    ${lib.optionalString (osu ? gameMode) (
      sed "themes/osu/theme.conf" "s/^gameMode=.*/gameMode=${osu.gameMode}/"
    )}
    ${lib.optionalString (osumania ? gameMode) (
      sed "themes/osumania/theme.conf" "s/^gameMode=.*/gameMode=${osumania.gameMode}/"
    )}
  '';
in
stdenvNoCC.mkDerivation {
  pname = "qylock";
  version = "0-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "Darkkal44";
    repo = "qylock";
    rev = "4bf1400a0383695fb6d3e12b28c35f996a3db9a4";
    sparseCheckout = [
      "quickshell-lockscreen"
      "themes/windows_7"
      "themes/osu"
    ];
    hash = "sha256-FdZiGscnnzuUiJvTDI20orEtt9a3GQaZziVvLRlGXu4=";
  };

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    ${confEdits}

    mkdir -p "$out/share/sddm/themes" "$out/share/qylock" "$out/bin"
    cp -r themes/. "$out/share/sddm/themes/"
    cp -r quickshell-lockscreen/. "$out/share/qylock/"

    qmlPath="${qt6.qt5compat}/lib/qt-6/qml:${qt6.qtdeclarative}/lib/qt-6/qml:${qt6.qtmultimedia}/lib/qt-6/qml:${qt6.qtsvg}/lib/qt-6/qml"

    makeWrapper "$out/share/qylock/lock.sh" "$out/bin/qylock-lock" \
      --set-default QS_THEME "${defaultTheme}" \
      --set QYLOCK_THEMES_ROOT "$out/share/sddm/themes" \
      --suffix QML2_IMPORT_PATH : "$qmlPath" \
      --suffix QML_IMPORT_PATH : "$qmlPath" \
      --prefix PATH : ${
        lib.makeBinPath [
          quickshell
          psmisc
          systemd
          coreutils
        ]
      }

    substituteInPlace "$out/share/qylock/lock.sh" \
      --replace-fail \
        'CONFIG_FILE="$HOME/.config/qylock/theme"
if [ -n "$1" ]; then
    export QS_THEME="$1"
elif [ -f "$CONFIG_FILE" ]; then
    export QS_THEME=$(cat "$CONFIG_FILE")
else
    export QS_THEME="nier-automata"
fi' \
        'if [ -n "$1" ]; then export QS_THEME="$1"; fi' \
      --replace-fail \
        'if [ -d "$DIR/../themes" ] && [ ! -d "$DIR/themes_link" ]; then
    export QS_THEME_PATH="$DIR/../themes/$QS_THEME"
else
    export QS_THEME_PATH="$DIR/themes_link/$QS_THEME"
fi' \
        'export QS_THEME_PATH="$QYLOCK_THEMES_ROOT/$QS_THEME"'

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -x "$out/bin/qylock-lock"
    test -f "$out/share/sddm/themes/windows_7/theme.conf"
    test -f "$out/share/sddm/themes/osu/theme.conf"
    runHook postInstallCheck
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "qylock SDDM and Quickshell lockscreen themes (sparse checkout)";
    homepage = "https://github.com/Darkkal44/qylock";
    license = lib.licenses.gpl3Only;
    mainProgram = "qylock-lock";
    platforms = lib.platforms.linux;
  };
}
