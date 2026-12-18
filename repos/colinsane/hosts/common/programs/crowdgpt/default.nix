{ ... }:
{
  sane.programs.crowdgpt = {
    sandbox.method = null; # TODO: sandbox
    persist.byStore.ephemeral = [
      ".local/share/crowdgpt"
    ];
  };
}
