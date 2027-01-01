{ lib, packagesFor }:
{
  anemoi = lib.modules.importApply ./anemoi { inherit packagesFor; };
  blueferry = ./blueferry;
  dnclient = lib.modules.importApply ./dnclient { inherit packagesFor; };
  credentialsd = lib.modules.importApply ./credentialsd { inherit packagesFor; };
  cascade = ./cascade;
  debspawn = lib.modules.importApply ./debspawn { inherit packagesFor; };
  dell-command-monitor = ./dell-command-monitor;
  keepassxc = ./keepassxc;
  keylime = ./keylime;
  tpm2cd = lib.modules.importApply ./tpm2cd { inherit packagesFor; };
  tubearchivist = ./tubearchivist;
  ublksrv = ./ublksrv;
}
