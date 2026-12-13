# Native RyGT on Linux and macOS

`nix build .#rygt` builds the relinker and Qt frontend for Linux or macOS, plus
the base Ryty runtime libraries on x86-64 Linux. Linux installs the GUI under
`$out/bin`; Darwin installs a `ryty-gui.app` under `$out/Applications` and
exposes its executable through `$out/bin/ryty-gui`. The relinker uses the Nix
toolchain's Linux dynamic loader by default.

The guest runtime keeps the PlayStation x86-64 ABI, including 16-byte `long
double`, so arm64 Darwin builds intentionally omit it. The x86-64 Darwin package
builds the converter, GUI and GT7's Mach-O supplemental library; the full base
guest runtime still needs its Windows memory and exception paths ported.

The repo's `gt7-ps4` package is the public magnet for the 116.3 GB CUSA24769
1.71 PKG set, and `gt7-ps5` contains PS5 PKGs for PPSA01317. These packages
materialize package files, not a directly runnable dump. `nix build .#rygt7`
prepares the PS4 game during its own build: it extracts the base PKG with
`orbis`, merges the `Fix_9.00` update (0100 -> 01.71), and ports `eboot.bin`
into the `GT7` executable, installing `GT7`, `libs/` and `app0/CUSA24769` under
`share/rygt7/game`. No porting happens at run time; `nix run .#rygt7` starts
the prepared `GT7` from that folder. `sce_sys/license.info` is skipped because
it is encrypted with a per-console key that the package does not carry.

On Darwin the prepared image targets `macos` instead of `linux`. Only the GT7
supplemental module in `libs/` is available there (and only on x86-64 Darwin),
because the base Ryty guest libraries are x86-64 Linux builds; a ported game
needs those modules before it can run.

The converted game and its `sce_module` game modules (SELF containers) are
ported together, and the native Linux runtime installs the placeholder PRXs
for the PS4 libraries it does not implement. `rygt7` then stubs every NID the
ported `GT7` imports that no loaded runtime library exports, and preloads those
stubs, so the loader no longer stops with `undefined symbol: <NID>`; each stub
prints `[stub] <NID>` on its first call. Booting still stops at the exports GT7
1.71 needs from shadGT's renderer (`libSceGnmDriver` and a few `libSceVideoOut`
calls). That renderer now builds for Linux, and `rygt` installs it as
`libSceVideoOut.prx` over the placeholder. `RENDERER-LINUX.md` has what the port
changes and which modules stay Windows-only.

For the generic `rygt` package, start with the decrypted `eboot.bin` and
`sce_module` folder from your own dump. Keep `app0/CUSA24769` beside the
converted output when the game needs its data and modules.

On x86-64 Linux, run these commands from a fresh writable directory:

```sh
rygt=$(nix build .#rygt --no-link --print-out-paths)
mkdir libs
cp --no-preserve=mode "$rygt"/lib/rygt/*.prx libs/
"$rygt/bin/ryty" --target linux --ps4 --app0 app0/CUSA24769 \
  --verify /path/to/dump/eboot.bin ./GT7
```

Add `--dry-run` to check conversion without writing a port. On Intel hosts,
add `--to-intel` to lower supported AMD-only instructions.

On macOS, switch to `--target macos`. The converter emits an x86-64 Mach-O image.
On Intel Macs use `nix build .#legacyPackages.x86_64-darwin.rygt`; on Apple
Silicon use the native arm64 tool build and run the converted x86-64 game under
Rosetta once the guest runtime port is complete.

x86-64 POSIX builds also install GT7's supplemental
`libs/libSceTextToSpeech.prx`. It exports all 31 NIDs GT7 imports and forwards
the SSL and video-recording calls to the loaded Ryty modules through `dlopen`
and `dlsym`, without the Windows import table used by upstream's PE build.

On x86-64, the build checks the GT7 supplemental library's real NID exports and
forwarding behavior. x86-64 Linux also checks the installed PRX socket bridge.
GT7 boot remains unverified: no GPU and no game data are available on the build
host. The GT-specific shadGT renderer builds for Linux, but its upscalers, video
export, write-watch layer, game patches and camera runtime stay Windows-only and
are switched off there (see `RENDERER-LINUX.md`). macOS has no renderer port yet.
