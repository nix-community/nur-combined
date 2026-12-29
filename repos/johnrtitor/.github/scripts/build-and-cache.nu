#!/usr/bin/env nu

const DEFAULT_BUILD_FLAGS = "--print-out-paths --print-build-logs --no-eval-cache"

const NIX_OUTPUTS_EVAL_EXPR = 'pkg:
  let
    toPaths = outs:
      map (out: if pkg ? ${out} then (pkg.${out}.outPath or pkg.${out}) else (pkg.outPath or pkg)) outs;
    fromInstall = if pkg ? meta.outputsToInstall && builtins.isList pkg.meta.outputsToInstall then toPaths pkg.meta.outputsToInstall else [];
    fromOutputs = if pkg ? outputs && builtins.isList pkg.outputs then toPaths pkg.outputs else [];
    direct = [ (pkg.outPath or pkg) ];
  in
    map toString (fromInstall ++ fromOutputs ++ direct)'

def print_warning [msg: string] {
    print $"(ansi yellow_bold)WARNING:(ansi reset) ($msg)"
}

def print_error [msg: string] {
    print -e $"(ansi red_bold)ERROR:(ansi reset) ($msg)"
}

def print_info [msg: string] {
    print $"(ansi cyan_bold)INFO:(ansi reset) ($msg)"
}

def prepare [cache_name: string] {
    touch build.log errors.log success.txt failures.txt
    mkdir logs

    print_info "Starting build preparation"

    if ($cache_name == "") {
        print_error "CACHIX_CACHE_NAME is required"
        exit 1
    }

    if (which cachix | is-empty) {
        print_error "cachix command not found"
        exit 1
    }

    let has_auth = ($env.CACHIX_AUTH_TOKEN? | is-not-empty) or ($env.CACHIX_SIGNING_KEY? | is-not-empty)
    if not $has_auth {
        print_warning "No cachix authentication token or signing key found"
    }
}

# Push store paths to Cachix with logging
def push_to_cachix [paths: list<string>, cache_name: string]: nothing -> bool {
    let push_paths = ($paths | uniq | where { |it| ($it | is-not-empty) and ($it | path exists) })
    if ($push_paths | is-empty) {
        return true
    }

    print_info $"Pushing paths to Cachix \(($cache_name)\):"
    for p in $push_paths {
        print $p
    }
    let paths_str = ($push_paths | str join "\n")
    let push_res = ($paths_str | ^cachix push $cache_name | complete)
    if $push_res.exit_code != 0 {
        print_error $"Failed to push paths to Cachix \(($cache_name)\)"
        return false
    }
    true
}

# Build a flake package and push its outputs to Cachix
def execute_nix_build [
    build_ref: string
    build_flags: string
    item_key: string
    display_title: string
    log_file: string
    cache_name: string
]: nothing -> bool {
    print -n $"* Building ($display_title)..."

    if ("abort" | path exists) {
        print $"(ansi red) ABORTED(ansi reset)"
        return false
    }

    let keepalive_pid = (
        try {
            ^bash -c "while true; do echo -ne '\u{1b}[1;36m BUILDING\u{1b}[0m\n* Building '$1' ('$2')...'; sleep 120; done >&2 & echo $!" -- $display_title $item_key
            | str trim
            | into int
        } catch {
            0
        }
    )

    $"--- Building: ($item_key) ---\nCommand: nix build ($build_ref) ($build_flags)\n" | save --force --raw $log_file

    if ("paths.tmp" | path exists) {
        try { rm -f paths.tmp }
    }

    let build_result = (try {
        ^bash -c "nix build \"$1\" $2 > paths.tmp 2> >(tee -a \"$3\" >&2)" -- $build_ref $build_flags $log_file | complete
    } catch {
        null
    })

    if $keepalive_pid != 0 {
        try { ^pkill -P $keepalive_pid } catch { }
        try { kill $keepalive_pid } catch { }
    }

    let exit_code = if ($build_result == null) {
        $env.LAST_EXIT_CODE? | default 1 | into int
    } else {
        $build_result.exit_code | into int
    }

    if ("paths.tmp" | path exists) {
        let tmp_content = (open --raw paths.tmp)
        if ($tmp_content != "") {
            $tmp_content | save --append --raw $log_file
        }
    }
    $"Exit code: ($exit_code)\n" | save --append --raw $log_file

    if $exit_code == 0 {
        mut all_paths = if ("paths.tmp" | path exists) {
            open --raw paths.tmp | lines | where { is-not-empty }
        } else {
            []
        }

        let eval_res = (^nix eval --no-eval-cache --json $build_ref --apply $NIX_OUTPUTS_EVAL_EXPR | complete)
        if $eval_res.exit_code == 0 {
            let eval_paths = (try { $eval_res.stdout | from json } catch { [] })
            for p in $eval_paths {
                if ($p | path exists) {
                    $all_paths = ($all_paths | append $p)
                }
            }
        }

        let push_paths = ($all_paths | uniq | where { |it| ($it | path exists) })
        if ("paths.tmp" | path exists) {
            try { rm -f paths.tmp }
        }

        let push_ok = (push_to_cachix $push_paths $cache_name)
        if $push_ok {
            print $"(ansi green) SUCCESS(ansi reset)"
            $"($item_key)\n" | save --append --raw success.txt
            return true
        } else {
            print $"(ansi red) FAILED(ansi reset) \(Cachix push failed\)"
            $"($item_key)\t($log_file)\n" | save --append --raw failures.txt
            return false
        }
    } else {
        print $"(ansi red) FAILED(ansi reset) \(Exit code: ($exit_code)\)"
        $"($item_key)\t($log_file)\n" | save --append --raw failures.txt
        if ("paths.tmp" | path exists) {
            try { rm -f paths.tmp }
        }
        return false
    }
}

def build_package [pkg: string, description: string, cache_name: string, build_flags: string]: nothing -> bool {
    let safe_pkg_name = ($pkg | str replace --all --regex '[^a-zA-Z0-9.-]' '_')
    let log_file = $"logs/($safe_pkg_name).log"
    let build_ref = if ($pkg | str contains "#") or ($pkg | str contains ":") or ($pkg | str starts-with ".") or ($pkg | str starts-with "/") {
        $pkg
    } else {
        $".#($pkg)"
    }
    let display_title = $"($description) \(($pkg)\)"

    execute_nix_build $build_ref $build_flags $pkg $display_title $log_file $cache_name
}

def main [target_json: string] {
    let cache_name = ($env.CACHIX_CACHE_NAME? | default "")
    let build_flags = ($env.BUILD_FLAGS? | default $DEFAULT_BUILD_FLAGS)

    prepare $cache_name

    let target = ($target_json | from json)
    let name = ($target.name? | default "" | into string)

    if ($name == "") {
        print_error "Target is missing required field: name"
        exit 1
    }

    print_info $"Building target: ($name)"
    let ok = (build_package $name "flake package" $cache_name $build_flags)

    if $ok {
        print $"(ansi green_bold)Build completed successfully.(ansi reset)"
    } else {
        print $"(ansi red_bold)Build failed.(ansi reset)"
        exit 1
    }
}
