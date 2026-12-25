{ ... }:
{
  sane.programs.eza = {
    # eza `ls` replacement
    # bwrap causes `/proc` files to be listed differently (e.g. `eza /proc/sys/net/ipv6/conf/`)
    # bwrap loses group info (so files owned by other users appear as owner "nobody")
    sandbox.tryKeepUsers = true; # to keep user/group info when running as root
    sandbox.autodetectCliPaths = "existing";
    sandbox.whitelistPwd = true;
    # eza.sandbox.extraHomePaths = [
    #   # so that e.g. `eza -l ~` can show which symlink exist
    #   # hol' up: this is almost like just un-sandboxing it
    #   ".persist/ephemeral"
    #   ".persist/plaintext"
    # ];
  };
}
