# crowcat-nixpkgs

Five Nix packages and ten independent Home Manager toolchains for
`x86_64-linux`. NEM also has a standalone Home Manager module. The flake pins
Nixpkgs and Home Manager 26.11. Modules use the package set supplied by the
caller, including for radare2 and its plugins.

## Packages

| Attribute | Provides |
| --- | --- |
| `nem` | Nix Evaluation Monitor, a CLI and interactive TUI for `nix eval` |
| `r2dec` | JavaScript decompiler plugin for radare2, built with QuickJS-NG |
| `r2ghidra` | Native Ghidra plugin for radare2 with x86 and x86-64 SLEIGH definitions |
| `weg-fm` | GTK4 file manager with the three-pane layout patch |
| `jscpd` | Copy/paste detector from the hash-pinned upstream Linux x64 GNU binary |

With `nix-command` and `flakes` enabled, select a package by name.

```sh
nix run github:crowcat75/crowcat-nixpkgs#nem -- eval --expr '1 + 1'
nix run github:crowcat75/crowcat-nixpkgs#jscpd -- --version
nix build github:crowcat75/crowcat-nixpkgs#r2dec
nix build github:crowcat75/crowcat-nixpkgs#r2ghidra
```

Building a plugin leaves it in the Nix store. Import the binary toolchain
to put both plugins and the SLEIGH data in the user plugin directory.

### NEM

```sh
nem --tui eval --json --expr 'builtins.genList (x: x * x) 10'
nem --cli --progress dynamic --no-graph eval --expr '(x: x + 1) 41'
nem --plain eval --raw --expr '"example"'
```

NEM prefers `nix` on PATH and falls back to the packaged Nix CLI. It uses
Linux procfs for process statistics. The monitor writes to stderr, leaving
stdout for evaluation results. Plain mode and non-interactive evaluation
pass through to Nix. Dynamic progress uses function tracing on Nix 2.4+
and can be expensive. Its ratio measures observed function exits and can
fall as new calls arrive. Only the exit status indicates completion.

Automatic graph sampling requires Nix 2.30+. Explicit `--profile FILE`
requires a Nix CLI with evaluator profiling support and a new destination.
Arguments, diagnostic messages and profiles may contain sensitive paths or
values. Review them before sharing.

## Home Manager

Add a flake input and commit the resulting lock file in your configuration.

```nix
inputs.crowcat-nixpkgs = {
  url = "github:crowcat75/crowcat-nixpkgs";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};
```

The example assumes your inputs are named `nixpkgs` and `home-manager`.
In your flake outputs, pass the desired paths to Home Manager's `modules`
list, or use `imports` in a module where the input is in scope.

```nix
let
  tools = inputs.crowcat-nixpkgs.homeManagerModules;
in {
  imports = [ tools.development tools.qa tools.nem ];
  programs.nem = {
    enable = true;
    ui = "tui";
    progress = "dynamic";
  };
}
```

Importing a toolchain installs its tools. No overlay or extra module
arguments are required. Direct package references use
`inputs.crowcat-nixpkgs.packages.x86_64-linux.nem`, for example.

| Module | Contents and behavior |
| --- | --- |
| `nem` | Defines `programs.nem`. Disabled by default when imported alone. |
| `benchmark` | hyperfine, perf and inferno |
| `binary` | radare2 with both plugins, ImHex, hex and ELF tools |
| `cli` | angle-grinder, jc and Navi with overridable styling |
| `debugging` | GDB tools, rr, tracing, Valgrind and Sysprof |
| `development` | just, entr, inotify-tools, jscpd, ast-grep, statix and text tools |
| `git` | Git utilities, forgit and Delta. Git and Zsh remain user choices. |
| `network` | Network diagnostics, traffic analysis, hardware and service tools |
| `nix` | NEM, nh, nix-index, dependency inspection, linting and packaging tools |
| `qa` | Trivy, Betterleaks and prek |
| `security` | Security assessment and auditing packages |

The toolchains do not grant privileges or start network daemons. Some tools
need kernel features, hardware or permissions provided by the host.

### Configuration and optional integrations

The Nix toolchain imports `nem` and defaults `programs.nem.enable` to true.
Importing both paths is supported. Set it to false to opt out. Override
`programs.nem.package` to choose another build. The module sets `NEM_UI`
from `ui` (`cli` by default, `tui`, `auto` or `plain`) and `NEM_PROGRESS`
from `progress` (`indeterminate` by default or `dynamic`). CLI flags take
precedence. The legacy `auto` value selects the TUI on compatible terminals.

Use the following settings with the corresponding modules.

```nix
{
  imports = with inputs.crowcat-nixpkgs.homeManagerModules; [ binary git cli ];

  # Use software rendering only for ImHex.
  crowcat.toolchains.binary.softwareRendering = true;
  # Set this to false if you already manage the radare2 plugin paths.
  crowcat.toolchains.binary.managePlugins = true;

  programs.git.enable = true;
  programs.delta.enableGitIntegration = true;
  programs.zsh.enable = true;
  crowcat.toolchains.git.enableForgitIntegration = true;

  programs.navi.settings.cheats.paths = [ "/example/cheats" ];
}
```

Hardware rendering follows the upstream ImHex default. Plugin management
defaults to true. Keep forgit integration off if you register the plugin
yourself. It defaults to off, as does Delta's Git integration. Replace the
example Navi path with your own directory. No cheatsheets are bundled.

Both the flake and NUR entry points leave three integrations optional.
Add the desired upstream flakes to your own inputs and lock them there.
The `flint` attribute in Nixpkgs is a number theory library. For the Nix
linter use [NotAShelf/flint](https://github.com/NotAShelf/flint).

```nix
inputs.flint.url = "github:NotAShelf/flint";
inputs.flake-graph.url = "github:nikitawootten/flake-graph";
inputs.nix-index-database = {
  url = "github:nix-community/nix-index-database";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

In a Home Manager module with those inputs in scope, for example,
include the database module only once.

```nix
{ pkgs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
in {
  imports = [
    inputs.crowcat-nixpkgs.homeManagerModules.nix
    inputs.nix-index-database.homeModules.default
  ];
  programs.nix-index-database.comma.enable = true;
  home.packages = [
    inputs.flint.packages.${system}.default
    inputs.flake-graph.packages.${system}.default
  ];
}
```

When Home Manager's command-not-found is enabled, the Nix toolchain defaults
the competing nix-index Bash and Zsh handlers to off.

## NUR compatibility

This repository is registered in NUR as [crowcat75](https://nur.nix-community.org/repos/crowcat75/).
The registration was merged in [NUR PR #1316](https://github.com/nix-community/NUR/pull/1316).

With the [NUR overlay](https://github.com/nix-community/NUR#using-flakes)
enabled, packages can be referenced in NixOS or Home Manager, for example.

```nix
home.packages = [ pkgs.nur.repos.crowcat75.nem ];
```

The root `default.nix` accepts `pkgs` and exposes `nem`, `r2dec`,
`r2ghidra`, `jscpd`, `weg-fm` and `homeModules`. For a local checkout, the entry
point can also be imported directly in Home Manager.

```nix
{ pkgs, ... }:
let
  repo = import /path/to/crowcat-nixpkgs { inherit pkgs; };
in {
  imports = [ repo.homeModules.qa ];
  home.packages = [ repo.nem ];
}
```

## Testing

Run these commands from the repository root. The package smoke test requires
Bash, a C compiler, jq and standard GNU tools. The PTY test requires Git,
Python 3, a working Nix store and a recent Nix CLI with evaluator profiling.

```sh
nix flake show
nix flake check --no-build
nix flake check
for pkg in nem jscpd r2dec r2ghidra weg-fm; do
  nix build --no-link -L ".#$pkg"
done
python3 nem/test/progress_integration.py --nem "$(nix eval --raw .#nem.outPath)/bin/nem"
r2=$(nix build --no-link --print-out-paths --inputs-from . nixpkgs#radare2)
bash checks/packages.sh "$r2" "$(nix eval --raw .#r2dec.outPath)" \
  "$(nix eval --raw .#r2ghidra.outPath)" "$(nix eval --raw .#jscpd.outPath)"
```

The NEM build runs both Cabal suites. The Home Manager check evaluates each
module, combined profiles and configuration overrides. The
[workflow](.github/workflows/check.yml) also provides a manual release check
that builds the full profile without activating it and tests the NUR entry
point with unstable Nixpkgs.

## Licensing

[MIT](LICENSE) covers NEM, the Nix expressions and documentation.
Upstream packages and their dependencies retain their own licenses. weg-fm uses GPL-3.0-or-later.

- [r2dec](https://github.com/wargio/r2dec-js/tree/32ada0dc8bffd1e3ec55d6134531eaae244502ed/LICENSES)
  uses BSD-3-Clause with MIT components including base64 and
  [QuickJS-NG](https://github.com/quickjs-ng/quickjs/blob/v0.8.0/LICENSE).
- [r2ghidra](https://github.com/radareorg/r2ghidra/blob/5f5e607bb9cfc8aefbb7a0f21735263716379fec/LICENSE.md)
  uses LGPL-3.0-only and links
  [ghidra-native](https://github.com/radareorg/ghidra-native/blob/c958826f04a63f76c1e2eb517c3a1bbca9045656/LICENSE)
  under Apache-2.0 and the system zlib library.
- [jscpd](https://github.com/kucherenko/jscpd/blob/v5.4.3/LICENSE) uses MIT.
  Its prebuilt executable includes third-party components.

Review the corresponding source, notices and relinking obligations before
redistributing binaries. This project publishes package recipes without a
binary cache.
