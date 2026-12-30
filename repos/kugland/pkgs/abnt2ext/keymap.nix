# Complete keymap file, for programs that cannot load a layout by its name.
{
  lib,
  runCommand,
  libxkbcommon,
  abnt2ext,
  xkbOptions ? [ ],
}:
runCommand "abnt2ext-${abnt2ext.version}.xkb"
  {
    nativeBuildInputs = [ libxkbcommon ];
    meta = abnt2ext.meta // {
      description = "ABNT2 Extended keyboard layout, compiled to a complete XKB keymap";
    };
  }
  ''
    xkbcli compile-keymap --format v1 \
      --include ${abnt2ext}/share/X11/xkb --include-defaults --layout abnt2ext \
      ${
        lib.optionalString (
          xkbOptions != [ ]
        ) "--options ${lib.escapeShellArg (lib.concatStringsSep "," xkbOptions)}"
      } > $out
  ''
