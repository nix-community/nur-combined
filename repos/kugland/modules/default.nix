{ inputs, ... }: {
  imports = [ inputs.flake-parts.flakeModules.modules ];
  flake.modules = {
    nixos = {
      abnt2ext = ./abnt2ext;
      adblock = ./adblock;
      alpineRecovery = ./alpine-recovery;
      autossh-tunnels = ./autossh-tunnels;
      bindMounts = ./bind-mounts;
      google-authenticator-singlesecret = ./google-authenticator-singlesecret;
      issue = ./issue;
      lanzaboote-memtest86 = ./lanzaboote-memtest86;
      locale-en-xx = ./locale-en-xx;
      psfnova = ./psfnova;
      upnp = ./upnp;
    };
    homeManager = {
      abnt2ext = ./abnt2ext/home-manager.nix;
    };
  };
}
