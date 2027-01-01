{ lib, packagesFor }:
{
  blueferry = ./blueferry;
  dnclient = lib.modules.importApply ./dnclient { inherit packagesFor; };
  credentialsd = lib.modules.importApply ./credentialsd { inherit packagesFor; };
  cascade = ./cascade;
  debspawn = ./debspawn;
  dell-command-monitor = ./dell-command-monitor;
  keepassxc = ./keepassxc;
  keylime = ./keylime;
  tpm2cd = lib.modules.importApply ./tpm2cd { inherit packagesFor; };
  tubearchivist = ./tubearchivist;
  ublksrv = ./ublksrv;
}
