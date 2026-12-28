{
  fetchFromGitHub,
  vimUtils,
  lib,
}:
let
  src = fetchFromGitHub {
    owner = "chriskempson";
    repo = "tomorrow-theme";
    # Upstream has no tags; update rev and hash manually.
    rev = "ccf6666d888198d341b26b3a99d0bc96500ad503";
    hash = "sha256-G9NOFKP9GX8lKIoHVska6xAY9AKKMenZuVkx0YgfQyA=";
  };
in
vimUtils.buildVimPlugin {
  pname = "tomorrow-theme";
  version = "unstable-2022-07-09";

  src = "${src}/vim";

  meta = {
    description = "Tomorrow theme for Vim";
    homepage = "https://github.com/chriskempson/tomorrow-theme";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
