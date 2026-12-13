{
  lib,
  runCommand,
  requireFile,
}:
{
  id ? "",
  hash ? "",
  name ? id,
  message ? ''
    This package requires a file or a directory.
    Please get it and add it to the Nix store:

      nix-store --add-fixed sha256 <file or a directory>

    Or override the package's argument.
  '',
  ...
}@args:
if hash == "" then
  runCommand name { } ''
    echo ${lib.escapeShellArg message} >&2
    exit 1
  ''
else
  requireFile {
    inherit name hash message;
  }
