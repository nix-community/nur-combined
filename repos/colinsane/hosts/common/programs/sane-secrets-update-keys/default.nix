{ ... }:
{
  # sane-secrets-update-keys is a thin wrapper around sops + some utilities.
  # a bit excessive sandboxing the whole thing even when the utils are sandboxed, eh.
  sane.programs.sane-secrets-update-keys = {
    sandbox.autodetectCliPaths = "existing";
    suggestedPrograms = [
      "findutils"
      "sops"
      "yes"
    ];
  };
}
