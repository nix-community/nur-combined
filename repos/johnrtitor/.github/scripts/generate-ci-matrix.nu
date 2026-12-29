#!/usr/bin/env nu

const DEFAULT_CHANNELS = [
  { name: "nixpkgs-unstable", nix_path: "nixpkgs=https://github.com/NixOS/nixpkgs/archive/refs/heads/nixpkgs-unstable.tar.gz" }
  { name: "nixos-unstable", nix_path: "nixpkgs=https://github.com/NixOS/nixpkgs/archive/refs/heads/nixos-unstable.tar.gz" }
  { name: "nixos-26.11", nix_path: "nixpkgs=https://github.com/NixOS/nixpkgs/archive/refs/heads/nixos-26.11.tar.gz" }
]

def is_valid_package_name [name: string]: nothing -> bool {
    if ($name | is-empty) {
        return false
    }
    $name =~ '^[A-Za-z0-9][A-Za-z0-9_+.\-]*$'
}

def load_overrides [toml_file: string = ".github/build-targets.toml"]: nothing -> list<any> {
    if not ($toml_file | path exists) {
        return []
    }

    let data = (open $toml_file)
    let targets = if ($data | describe | str starts-with "record") {
        $data.targets? | default []
    } else {
        $data
    }

    $targets
        | where { |t| ($t.name? | default "" | into string | is-not-empty) }
        | where { |t|
            let name = ($t.name | into string)
            let valid = (is_valid_package_name $name)
            if not $valid {
                print -e $"(ansi yellow_bold)WARNING:(ansi reset) Ignoring override with invalid package name: ($name)"
            }
            $valid
        }
}

def discover_packages []: nothing -> list<string> {
    let res = (^nix eval --json .#packages.x86_64-linux --apply builtins.attrNames | complete)
    if $res.exit_code != 0 {
        print -e $"(ansi red_bold)ERROR:(ansi reset) Failed to discover packages from flake"
        print -e $res.stderr
        exit 1
    }

    let names = (try { $res.stdout | from json } catch {
        print -e $"(ansi red_bold)ERROR:(ansi reset) Could not parse flake package names"
        exit 1
    })

    $names | where { |name|
        let valid = (is_valid_package_name ($name | into string))
        if not $valid {
            print -e $"(ansi yellow_bold)WARNING:(ansi reset) Ignoring discovered package with invalid name: ($name)"
        }
        $valid
    }
}

# Return true if a package is buildable on a given channel (mirrors ci.nix isBuildable).
def is_package_buildable [
    channel_url: string
    package: string
]: nothing -> bool {
    if not (is_valid_package_name $package) {
        return false
    }
    let nix_expr = "
      let
        pkgs = import (builtins.fetchTarball \"" + $channel_url + "\") { config.allowUnfree = true; };
        nur = import ./default.nix { inherit pkgs; };
        p = nur.${" + $"\"($package)\"" + "};
        isDerivation = builtins.isAttrs p && p ? type && p.type == \"derivation\";
        licenseFromMeta = p.meta.license or [];
        licenseList = if builtins.isList licenseFromMeta then licenseFromMeta else [licenseFromMeta];
      in isDerivation && !(p.meta.broken or false) && builtins.all (license: license.free or true) licenseList
    "

    let res = (^nix eval --json --impure --expr $nix_expr | complete)
    if $res.exit_code != 0 {
        return false
    }

    try { $res.stdout | from json | into bool } catch { false }
}

# Return package names that are buildable on a given channel (ci.nix isBuildable filter).
def buildable_packages_for_channel [
    channel: record<name: string, nix_path: string>
    packages: list<string>
]: nothing -> list<string> {
    let channel_url = ($channel.nix_path | str replace --regex '^nixpkgs=' '')

    $packages | where { |pkg| is_package_buildable $channel_url $pkg }
}

def main [
    --toml-file: string = ".github/build-targets.toml"
] {
    if ($env.NIX_STORE? == "null") {
        hide-env NIX_STORE
    }

    let overrides = (load_overrides $toml_file)
    let packages = (discover_packages)
    let default_channel_names = ($DEFAULT_CHANNELS | get name)

    print $"Discovered packages: ($packages | to json -r)"
    print $"Overrides: ($overrides | to json -r)"

    mut matrix: list<any> = []

    for channel in $DEFAULT_CHANNELS {
        let buildable = (buildable_packages_for_channel $channel $packages)
        print $"Buildable on ($channel.name): ($buildable | to json -r)"

        for pkg in $packages {
            let override = ($overrides | where { |t| ($t.name? | default "") == $pkg } | first)
            let allowed_channels = if ($override | is-empty) {
                $default_channel_names
            } else {
                $override.build_channels? | default $default_channel_names
            }

            let is_allowed = ($allowed_channels | any { |c| $c == $channel.name })
            let is_buildable = ($buildable | any { |p| $p == $pkg })

            if $is_allowed and $is_buildable {
                $matrix = ($matrix | append {
                    name: $pkg
                    channel: $channel.name
                    nix_path: $channel.nix_path
                })
            } else if $is_allowed and (not $is_buildable) {
                print $"Skipping ($pkg) on ($channel.name): filtered out by ci.nix buildability rules"
            }
        }
    }

    let compact = ($matrix | to json -r)
    print $"CI matrix: ($compact)"

    if ($env.GITHUB_OUTPUT? | is-not-empty) {
        $"matrix=($compact)\nhas_targets=($matrix | is-not-empty)\n"
        | save --append --raw $env.GITHUB_OUTPUT
    }
}
