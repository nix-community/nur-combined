# gt5-recomp

This package builds the Linux Vulkan or macOS Metal version from the pinned
GT5 Recomp and `ps3recomp` sources. The build lifts the game code from the
game files, which are not stored in this repository.

By default it takes its game disc from the `gt5` package (a torrent of the
Europe BCES00569 disc). The disc's executable is still locked there
(`PS3_GAME/USRDIR/EBOOT.BIN`), so the build unlocks it with the port's own
`ps3_unlock.py` and RPCS3's pinned key sources, both fetched as fixed-output
derivations:

```sh
nix build .#gt5-recomp
```

To use your own copy instead, override `gameFiles` with either layout. A disc
root with a title-id directory:

```text
/path/to/gt5-disc/
└── BCES00569/PS3_GAME/
    ├── PARAM.SFO
    └── USRDIR/
        ├── EBOOT.BIN
        └── GT.VOL
```

or a directory with a decrypted `EBOOT.elf` next to `PS3_GAME/`:

```text
/path/to/gt5-files/
├── EBOOT.elf
└── PS3_GAME/
    ├── PARAM.SFO
    └── USRDIR/
        └── GT.VOL
```

In both cases the build takes the title's `PS3_GAME` and, when only the locked
`EBOOT.BIN` is present, unlocks it. Override the disc like this:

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
package requires an x86-64-v3 CPU and builds with upstream's AVX2 mode.
The upstream recompiler currently emits x86-64 code, so Apple Silicon is not a
supported target. Linux uses Vulkan; macOS uses the pinned runtime's Metal
backend.
