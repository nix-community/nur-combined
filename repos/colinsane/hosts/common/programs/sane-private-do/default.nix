{ ... }:
{
  sane.programs.sane-private-do = {
    # because `mount` is a cap_sys_admin syscall, there's no great way to mount stuff dynamically like this.
    # instead, we put ourselves in a mount namespace, do the mount, and drop into a shell or run a command.
    # this actually has an OK side effect, that the mount isn't shared, and so we avoid contention/interleaving that would cause the ending `umount` to fail.
    # cap_sys_admin is needed to mount stuff.
    # ordinarily /run/wrappers/bin/mount would do that via setuid, but sandboxes have no_new_privs by default.
    sandbox.capabilities = [ "sys_admin" ];
    # `sane-private-do` acts as a launcher, so give it access to anything it could possibly need.
    # (crucially, that includes the backing store)
    sandbox.net = "all";
    sandbox.extraPaths = [ "/" ];
  };
}
