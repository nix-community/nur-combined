{ pkgs, ... }:
{
  sane.programs.sane-secrets-unlock = {
    packageUnwrapped = pkgs.sane-secrets-unlock;
    sandbox.extraHomePaths = [
      ".ssh/id_ed25519" # XXX: the the age key is derived from the *private* key: we can't use ssh-agent for this.
      ".ssh/id_ed25519.pub"
      ".config/sops"
    ];
    fs.".config/sops".dir = { };

    suggestedPrograms = [
      "ssh-to-age"
    ];

    # automatically unlock the secrets at login.
    services.sane-secrets-unlock = {
      description = "sane-secrets-unlock: make secrets in ~/knowledge readable";
      startCommand = "sane-secrets-unlock";
      cleanupCommand = "rm -f ~/.config/sops/age/keys.txt";
      depends = [ "gocryptfs-private" ];
      partOf = [ "private-storage" ];
    };
  };
}
