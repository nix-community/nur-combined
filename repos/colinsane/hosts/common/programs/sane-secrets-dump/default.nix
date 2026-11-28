{ ... }:
{
  sane.programs.sane-secrets-dump.sandbox.extraHomePaths = [
    ".config/sops"
    "knowledge/secrets"
  ];
  sane.programs.sane-secrets-dump.suggestedPrograms = [
    "gnugrep"
    "oath-toolkit"
    "sops"
  ];
}
