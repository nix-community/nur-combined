{ ... }:
{
  sane.programs.losetup = {
    # support: `sudo losetup /dev/loop0 /path/to/image.img`, `sudo losetup -f image.img`
    sandbox.autodetectCliPaths = "existing";

    # sandbox.capabilities = [
    #   # "dac_override" # open the backing file when owned by other user
    #   "sys_admin" # LOOP_CONFIGURE / LOOP_SET_FD / LOOP_CLR_FD ioctls
    # ];
    # sandbox.tryKeepUsers = true;
    # sandbox.extraPaths = [
    #   "/sys/block" # loop iteration and backing-file metadata
    # ];
  };
}
