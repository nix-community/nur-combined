{pkgs, ...}: {
  users.users.ac = {
    isNormalUser = true;
    # programs.zsh.enable is declared in modules/apps/utilities/zsh.nix.
    shell = pkgs.zsh;
    extraGroups = [
      # networkmanager: enabled in modules/core/network.nix
      "networkmanager"
      # wheel: NixOS administrative access and sudo
      "wheel"
      # docker and libvirtd each grant root without a password (docker run -v /:/host,
      # or a system VM that attaches a host disk). Kept on purpose: see
      # docs/adr/0001-accept-root-equivalent-docker-and-libvirt-groups.md.
      # docker: required by enabled Docker feature modules
      "docker"
      # video: standard graphics and device access
      "video"
      # libvirtd, kvm: originate from modules/apps/utilities/qemu.nix
      "libvirtd"
      "kvm"
    ];
  };
}
