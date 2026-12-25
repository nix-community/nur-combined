{ ... }:
{
  sane.programs.sshfs-fuse = {
    # N.B. if you call sshfs-fuse from the CLI -- without `mount.fuse` -- disable sandboxing
    sandbox.net = "all";
    sandbox.autodetectCliPaths = "parent";
    # sshfs-fuse.sandbox.extraPaths = [
    #   "/dev/fd"  # fuse.mount3 -o drop_privileges passes us data over /dev/fd/3
    #   "/mnt"  # XXX: not sure why i need all this, instead of just /mnt/desko, or /mnt/desko/home, etc
    # ];
    sandbox.extraHomePaths = [
      ".ssh/id_ed25519" # TODO: add -o foo,bar=path/to/thing style arguments to autodetection
    ];
    sandbox.keepPids = true; # XXX: bwrap didn't need this, but bunpen does. why?
  };
}
