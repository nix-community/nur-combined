{ ... }:
{
  sane.programs.sequoia-sq = {
    # sequoia-sq.packageUnwrapped = pkgs.sequoia-sq.overrideAttrs (_: {
    #   # XXX(2024-07-30): sq_autocrypt_import test failure: "Warning: 9B7DD433F254904A is expired."
    #   doCheck = false;
    # });
    buildCost = 1;
    sandbox.whitelistPwd = true;
    sandbox.autodetectCliPaths = "existingFileOrParent"; # supports `-o <file-to-create>`
  };
}
