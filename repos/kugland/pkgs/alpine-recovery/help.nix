# The default help text, without the commands that the image does not have.
{
  lib,
  wifi ? true,
}:
let
  text = builtins.readFile ./files/help;
in
if wifi then
  text
else
  lib.concatStringsSep "\n" (
    lib.filter (line: !lib.hasSuffix " wifi-up" line) (lib.splitString "\n" text)
  )
