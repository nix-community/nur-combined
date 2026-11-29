{ ... }:
{
  sane.programs.sane-secrets-dump = {
    sandbox.extraHomePaths = [
      ".config/sops"
      "knowledge/secrets"
    ];
    suggestedPrograms = [
      "gnugrep"
      "oath-toolkit"
      "sops"
    ];
  };
}
