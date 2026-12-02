# Downhill Revived

This package builds the PC port from the pinned upstream source. Upstream requires the retail USA
PS2 executable to generate the game-specific assembly and assets. The package accepts the extracted
`SCUS_971.77` file as `gameExecutable`, or a disc ISO containing it as `gameISO`; it does not put the
provided game data in the source tree or output.

```sh
nix build --impure --expr '
  let
    flake = builtins.getFlake (toString ./.);
    pkgs = import flake.inputs.nixpkgs {
      system = builtins.currentSystem;
      config.allowUnfree = true;
      config.android_sdk.accept_license = true;
    };
    packages = import ./. {
      inherit pkgs;
      inputs = flake.inputs;
      on-nur-search = false;
    };
  in packages.downhill-revived.override {
    gameISO = /absolute/path/to/game.iso;
  }
'
```

The executable, whether provided directly or extracted from the ISO, must be the USA disc file with SHA-1
`4e25a222ad8a475b5d26c2e928e90b5f2b7075eb`. The package supports x86_64 Linux and Apple Silicon
macOS. OpenSave's `opensave_patched` package includes the matching Downhill Revived save preset.

To build from the extracted executable instead, set `gameExecutable` to its path. Set only one of
`gameExecutable` and `gameISO`.
