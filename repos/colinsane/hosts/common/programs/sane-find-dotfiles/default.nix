{ ... }:
{
  sane.programs.sane-find-dotfiles = {
    sandbox.method = "bunpen";
    sandbox.extraHomePaths = [
      "/"
      ".persist/ephemeral"
      ".persist/plaintext"
    ];
  };
}
