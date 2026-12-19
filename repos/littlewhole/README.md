# LittleWhole NUR Packages

Nix User Repository packages maintained by LittleWhole.

## Pairview

```nix
{ pkgs ? import <nixpkgs> { } }:
let nur = import (builtins.fetchTarball "https://github.com/LittleWhole/nur-packages/archive/main.tar.gz") { inherit pkgs; };
in nur.pairview
```

The `pairview` package builds from the tagged Pairview source release.
