# Native RyGT on Linux

`nix build .#rygt` builds the relinker, Qt frontend and base Ryty runtime
libraries for x86-64 Linux. The relinker uses the Nix toolchain's dynamic
loader by default.

The repo's `gt7` package contains PS5 PKGs for PPSA01317. For native conversion,
start with the decrypted `eboot.bin` from your own PS5 dump. Keep
`sce_module` beside the input so Ryty can process the game's modules.

Run these commands from a fresh writable directory:

```sh
rygt=$(nix build .#rygt --no-link --print-out-paths)
mkdir libs
cp --no-preserve=mode "$rygt"/lib/rygt/*.prx libs/
"$rygt/bin/ryty" --target linux --ps5 --verify /path/to/dump/eboot.bin ./gt7.elf
```

Add `--dry-run` to check conversion without writing a port. On Intel hosts,
add `--to-intel` to lower supported AMD-only instructions.

The build checks the Linux ELF output and exercises the installed PRX socket
bridge. GT7 boot with the base Ryty Vulkan renderer remains unverified. The
GT-specific shadGT integration targets the PS4 title and still needs Linux
implementations for its Win32 memory, exception and media paths.
