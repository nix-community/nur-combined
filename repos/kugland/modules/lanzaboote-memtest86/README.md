# lanzaboote-memtest86

Options: none of its own; it uses `boot.loader.systemd-boot.memtest86` from
nixpkgs

Puts [Memtest86+](https://www.memtest.org/) in the boot menu of hosts with
[lanzaboote](https://github.com/nix-community/lanzaboote), signed for Secure
Boot. nixpkgs has an option for this, but it does nothing with lanzaboote.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.lanzaboote-memtest86 ];
  boot.loader.systemd-boot.memtest86.enable = true;
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`). Leave
`boot.loader.systemd-boot.enable` off, as lanzaboote requires.
`memtest86.sortKey` sets the position in the menu. The default,
`"o_memtest86"`, comes after lanzaboote's generations.

## What it does

- If lanzaboote and `memtest86.enable` are both on, adds
  `install-memtest86.service`. It signs Memtest86+ with
  `boot.lanzaboote.privateKeyFile` and `publicKeyFile`, and writes it and its
  menu entry to the ESP. This happens when the system is activated or boots,
  because the private key must stay out of the Nix store.
- Writes the image again only if Memtest86+ or the key changed, or if the
  image is damaged.
- Without lanzaboote, does nothing, and the option works as in nixpkgs.

Only the ESP in `boot.loader.efi.efiSysMountPoint` gets the image, not those
in `boot.lanzaboote.extraEfiSysMountPoints`.

## Removing it from a host

Turning the option off leaves the files on the ESP. Delete
`EFI/memtest86plus/` and `loader/entries/memtest86plus.conf` by hand.
