{ ... }:
{
  sane.programs.crowdgpt = {
    sandbox.net = "clearnet";
    persist.byStore.ephemeral = [
      ".local/share/crowdgpt"
    ];
  };
}
