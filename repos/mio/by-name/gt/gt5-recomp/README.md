# gt5-recomp

This package builds the Linux Vulkan or macOS Metal version from the pinned
GT5 Recomp and `ps3recomp` sources. The build lifts the game code from the
provided game files, so they are an explicit package argument and are not
stored in this repository.

Provide a directory with this layout:

```text
/path/to/gt5-files/
├── EBOOT.elf                 # decrypted executable from your own disc
└── PS3_GAME/
    ├── PARAM.SFO
    └── USRDIR/
        └── GT.VOL
```

Build with a package override (replace the platform and path as needed):

```sh
nix build --impure --expr '
  let
    flake = builtins.getFlake (toString ./.);
    pkgs = flake.legacyPackages.x86_64-linux;
  in
  pkgs.gt5-recomp.override { gameFiles = /path/to/gt5-files; }
'
```

The supported build targets are `x86_64-linux` and `x86_64-darwin`. The
upstream recompiler currently emits x86-64 code, so Apple Silicon is not a
supported target. Linux uses Vulkan; macOS uses the pinned runtime's Metal
backend.
