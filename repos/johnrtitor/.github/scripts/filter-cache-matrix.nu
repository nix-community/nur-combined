#!/usr/bin/env nu

const NIX_APPLY_EXPR = 'pkg:
  let
    installedOutputs =
      if pkg ? meta.outputsToInstall && builtins.isList pkg.meta.outputsToInstall
      then map (out: if pkg ? ${out} then (pkg.${out}.outPath or pkg.${out}) else (pkg.outPath or pkg)) pkg.meta.outputsToInstall
      else [ (pkg.outPath or pkg) ];
  in
    map toString installedOutputs'

# Test whether a given narinfo URL exists in the target binary cache
def check_cache [url: string]: nothing -> bool {
    try {
        (http head -f -e -m 5sec $url).status == 200
    } catch {
        (^curl -sSf -I --max-time 5 $url | complete).exit_code == 0
    }
}

# Resolve cache_name and raw_targets regardless of positional argument order
def resolve_args [arg1?: string, arg2?: string]: nothing -> record<cache_name: string, raw_targets: any> {
    let is_target = { |x|
        ($x | is-not-empty) and (
            ($x | str starts-with "[") or ($x | str starts-with "{") or ($x | path exists)
        )
    }

    match [$arg1 $arg2] {
        [$a $b] if ($b | is-not-empty) => {
            if (do $is_target $a) {
                { cache_name: $b, raw_targets: $a }
            } else {
                { cache_name: $a, raw_targets: $b }
            }
        }
        [$a _] if ($a | is-not-empty) => {
            if (do $is_target $a) {
                { cache_name: ($env.CACHIX_CACHE_NAME? | default "johnrtitor"), raw_targets: $a }
            } else {
                { cache_name: $a, raw_targets: null }
            }
        }
        _ => {
            { cache_name: ($env.CACHIX_CACHE_NAME? | default "johnrtitor"), raw_targets: null }
        }
    }
}

# Load build-target overrides and return only cache=true targets.
def load_cache_targets [raw: any, toml_file: string = ".github/build-targets.toml"]: nothing -> list<any> {
    let data = if ($raw | is-not-empty) {
        if ($raw | path exists) {
            open $raw
        } else if ($raw | str starts-with "[") or ($raw | str starts-with "{") {
            $raw | from json
        } else {
            error make { msg: $"Cannot load targets from: ($raw)" }
        }
    } else if ($toml_file | path exists) {
        open $toml_file
    } else {
        {}
    }

    let targets = if ($data | describe | str starts-with "record") {
        $data.targets? | default []
    } else {
        $data
    }

    ($targets
        | where { |t| ($t.cache? | default false) == true }
        | each { |t|
            {
                name: ($t.name? | default "" | into string)
                large_build: ($t.large_build? | default false)
            }
        }
        | where { |t| ($t.name | is-not-empty) })
}

# Predicate: determine if a flake package target is missing from caches and must be built
def target_needs_build [
    target: record
    caches: list<record<url: string, label: string>>
]: nothing -> bool {
    let name = ($target.name? | default "")

    if ($name | is-empty) {
        print "Skipping empty target name."
        return false
    }

    let ref = $".#($name)"
    let eval_res = (^nix eval --no-eval-cache --json $ref --apply $NIX_APPLY_EXPR | complete)
    if $eval_res.exit_code != 0 {
        print $"Could not evaluate ($name), adding to build matrix."
        return true
    }

    let out_paths = (try { $eval_res.stdout | from json | uniq } catch { [] })
    if ($out_paths | is-empty) {
        print $"Could not evaluate ($name), adding to build matrix."
        return true
    }

    for out_path in $out_paths {
        if ($out_path | is-empty) { continue }
        let hash = ($out_path | path basename | split row '-' | first)

        # Lazy streaming search: short-circuits on the first cache hit
        let hit = ($caches | where { |c| check_cache $"($c.url)/($hash).narinfo" } | first)
        if ($hit | is-not-empty) {
            print $"Output path ($out_path) \(($hash)\) for target ($name) is already in ($hit.label)."
        } else {
            print $"Target ($name) output ($out_path) \(($hash)\) is missing from all caches."
            return true
        }
    }

    print $"Target ($name): all required outputs are cached, skipping."
    false
}

def main [
    arg1?: string
    arg2?: string
] {
    if ($env.NIX_STORE? == "null") {
        hide-env NIX_STORE
    }

    let resolved = (resolve_args $arg1 $arg2)
    let cache_name = $resolved.cache_name
    let targets = (load_cache_targets $resolved.raw_targets)

    print $"Cache-enabled targets: ($targets | to json -r)"
    print $"Cache name: ($cache_name)"

    let caches = [
        { url: $"https://($cache_name).cachix.org", label: "your Cachix" }
        { url: "https://cache.nixos.org", label: "upstream NixOS cache" }
        { url: "https://nix-community.cachix.org", label: "nix-community cache" }
    ]

    let missing_targets = ($targets | where { |target| target_needs_build $target $caches })
    let compact_targets = ($missing_targets | to json -r)
    print $"Filtered targets: ($compact_targets)"

    if ($env.GITHUB_OUTPUT? | is-not-empty) {
        $"targets=($compact_targets)\nhas_targets=($missing_targets | is-not-empty)\n"
        | save --append --raw $env.GITHUB_OUTPUT
    }
}
