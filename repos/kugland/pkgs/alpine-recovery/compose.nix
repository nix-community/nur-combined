# Loads the compose table of a keymap. The binary keymaps that BusyBox's loadkmap
# reads leave it out, so most dead keys would give two characters instead of one.
# loadkeys could load it, but it is not on the ISO.
{
  pkgsStatic,
  kbd,
  consoleEnv,
  keymap,
}:
pkgsStatic.runCommandCC "alpine-recovery-load-compose"
  {
    nativeBuildInputs = [ kbd ];
  }
  ''
    export LOADKEYS_KEYMAP_PATH="${consoleEnv}/share/keymaps/**"
    loadkeys -u --mktable ${pkgsStatic.lib.escapeShellArg "${keymap}"} > defkeymap.c
    sed -n '/^struct kbdiacruc accent_table/,$p' defkeymap.c > accent_table.h
    # The table has characters, which may be above 127.
    $CC -Wall -Werror -Os -s -funsigned-char -I. -o $out ${./files/load-compose.c}
  ''
