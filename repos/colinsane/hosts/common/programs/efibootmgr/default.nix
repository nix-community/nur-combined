{ ... }:
{
  sane.programs.efibootmgr = {
    sandbox.extraPaths = [
      "/sys/firmware/efi"
    ];
  };
}
