{ ... }:
{
  sane.programs.git-cinnabar = {
    sandbox.net = "clearnet";
    sandbox.whitelistPwd = true;
    sandbox.whitelistSsh = true; # for `git-remote-hg`, executed by `git clone hg::ssh://...`
    sandbox.extraHomePaths = [
      ".config/git"
      # even with `whitelistPwd`, git-cinnabar has to crawl *up* the path -- which isn't necessarily in the sandbox -- to locate parent .git files
      "dev"
      "ref"
    ];
  };
}
