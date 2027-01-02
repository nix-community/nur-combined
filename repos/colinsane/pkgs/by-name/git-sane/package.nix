{
  delta,
  difftastic,
  git,
  gnugrep,
  static-nix-shell,
  symlinkJoin,
}:
let
  commands = {
    git-cherry-pick = static-nix-shell.mkBash {
      pname = "git-cherry-pick";
      srcRoot = ./.;
      packages = {
        inherit git;
      };
    };
    git-pr = static-nix-shell.mkBash {
      pname = "git-pr";
      srcRoot = ./.;
      packages = {
        inherit git;
      };
    };
    git-pshow = static-nix-shell.mkBash {
      pname = "git-pshow";
      srcRoot = ./.;
      packages = {
        inherit
          delta
          difftastic
          git
          gnugrep
          ;
      };
    };
    git-work = static-nix-shell.mkBash {
      pname = "git-work";
      srcRoot = ./.;
      packages = {
        inherit git;
      };
    };
  };
in
symlinkJoin {
  name = "git-sane";
  paths = builtins.attrValues commands;
  passthru = commands;
}
