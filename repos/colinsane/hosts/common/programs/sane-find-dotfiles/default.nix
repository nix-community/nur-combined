{ ... }:
{
  sane.programs.sane-find-dotfiles.sandbox = {
    method = "bunpen";
    extraHomePaths = [
      "/"
      ".persist/ephemeral"
      ".persist/plaintext"
    ];
  };
}
