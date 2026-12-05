# Ring Fit Recomp build kit

Build the Linux version from the Radicle source using the upstream build scripts. Install this package and run
`ring-fit-recomp-build`. On first run, it copies the pinned source into
`$XDG_DATA_HOME/ring-fit-recomp/source` (or `~/.local/share/ring-fit-recomp/source`) and creates
`config.local.toml`. Its base dump and 1.2.0 update default to the NSPs from the `ring-fit` package.
Edit that file to set your console keys, then run the command again.

The build needs about 60 GB of working space. It runs upstream's hactool build, game extraction, recompilation,
shader translator build, and native Linux game build. The resulting executable is
`build/rfa120/ringfit`; run it with `ring-fit-recomp-play` so the Nix runtime libraries are available. It uses the
local extracted game files. Nix builds the build kit, not the game, because those game files and keys must be supplied
locally.
