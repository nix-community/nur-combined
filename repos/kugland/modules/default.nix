{ inputs, ... }: {
  imports = [ inputs.flake-parts.flakeModules.modules ];
  flake.modules = {
    nixos = {
      adblock = ./adblock;
      alpineRecovery = ./alpine-recovery;
      autossh-tunnels = ./autossh-tunnels;
      bindMounts = ./bind-mounts;
      google-authenticator-singlesecret = ./google-authenticator-singlesecret;
      issue = ./issue;
      locale-en-xx = ./locale-en-xx;
      upnp = ./upnp;
    };
  };
}
