# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

[![Build and populate cache](https://github.com/JohnRTitor/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)](https://github.com/JohnRTitor/nur-packages/actions)
[![Cachix Cache](https://img.shields.io/badge/cachix-johnrtitor-blue.svg)](https://johnrtitor.cachix.org)

## Packages

| Attribute | Description |
|---|---|
| `rust-anything` | MCP server for rewriting apps to Rust, one piece at a time |
| `rscode` | VS Code, rebuilt in Rust (RSCode), built from source |
| `opera` | Opera browser (unfree), latest stable with an update script |
| `microcode-amd-platomav` | AMD CPU microcode image from platomav's CPUMicrocodes (unfree) |
| `plasma-xdg-menu-schemas` | XDG menu definitions from Plasma Workspace |
| `chrome-devtools-mcp` | Chrome DevTools MCP server for AI coding agents |

## Usage

### NUR

```nix
{
  inputs.nur.url = "github:nix-community/NUR";
}
```

then use `nur.repos.JohnRTitor.<package>`. Unfree packages still require
`nixpkgs.config.allowUnfree = true`.

### Flake

```nix
{
  inputs.nur-packages.url = "github:JohnRTitor/nur-packages";
  inputs.nur-packages.inputs.nixpkgs.follows = "nixpkgs";
}
```

and use `inputs.nur-packages.packages.${system}.<package>`.

### Overlay

```nix
{
  inputs.nur-packages.url = "github:JohnRTitor/nur-packages";
  inputs.nur-packages.inputs.nixpkgs.follows = "nixpkgs";
}
```

then add the overlay:

```nix
nixpkgs.overlays = [ inputs.nur-packages.overlay ];
```

and use `pkgs.<package>`.

### Non-flake

```sh
nix-build -A rust-anything
```

For unfree packages:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix-build -A opera
```

## Updating

Packages that upstream a release carry an update script:

```sh
nix run nixpkgs#nix-update -- --flake . <package>
```

`opera` has its own `pkgs/opera/update.sh` because Opera publishes many
platform-specific versions under the same directory listing.
