{
  lib,
  fishPlugins,
  source,
}:
fishPlugins.buildFishPlugin {
  pname = "replay-fish";
  inherit (source) src;
  # Version the tracked HEAD commit as unstable.
  version = "0-unstable-${source.date}";
  preferLocalBuild = true;

  meta = {
    description = "Run Bash commands, replay changes in Fish";
    homepage = "https://github.com/jorgebucaran/replay.fish";
    license = lib.licenses.mit;
    maintainers = [
      {
        name = "mzwing";
      }
    ];
    platforms = lib.platforms.all;
  };
}
