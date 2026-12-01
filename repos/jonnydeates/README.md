# nur-packages

Jon Deates' [NUR](https://github.com/nix-community/NUR) repository.

![Build and populate cache](https://github.com/JonnyDeates/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)

| Attribute | What it is |
|---|---|
| `space-wallpaper` | [Animated space wallpaper](https://github.com/JonnyDeates/nix-space-wallpaper) for Wayland: a GLSL starfield with a new scene every half hour |

Modules (`nixosModules.space-wallpaper`, `homeModules.space-wallpaper`) add
`services.space-wallpaper`; see the
[space-wallpaper README](https://github.com/JonnyDeates/nix-space-wallpaper#readme) for its options.

## Use

With NUR set up ([instructions](https://github.com/nix-community/NUR#installation)):

```nix
environment.systemPackages = [ pkgs.nur.repos.jonnydeates.space-wallpaper ];
```

Or as a flake input:

```nix
inputs.jonnydeates.url = "github:JonnyDeates/nur-packages";

# NixOS
imports = [ inputs.jonnydeates.nixosModules.space-wallpaper ];
# Home Manager
imports = [ inputs.jonnydeates.homeModules.space-wallpaper ];

services.space-wallpaper = {
  enable = true;
  monitors = [ "DP-1" ];
};
```
