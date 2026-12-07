{
  lib,
  fishPlugins,
  source,
}:
fishPlugins.buildFishPlugin {
  pname = "getopts-fish";
  inherit (source) src;
  # Version the tracked HEAD commit as unstable.
  version = "0-unstable-${source.date}";
  preferLocalBuild = true;

  meta = {
    description = "Parse CLI options in Fish";
    homepage = "https://github.com/jorgebucaran/getopts.fish";
    license = lib.licenses.mit;
    maintainers = [
      {
        name = "mzwing";
      }
    ];
    platforms = lib.platforms.all;
  };
}
