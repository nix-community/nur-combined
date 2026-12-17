# shellcheck shell=bash
# Functions for mkSwiftPackage's artifacts derivation, whose source only has the
# manifests: writes an empty stub for every target of the package and of the
# local packages it depends on, so `swift build` only compiles the dependencies
# for real.

# swiftpmStubPlugin <capability json>
swiftpmStubPlugin() {
    if jq --exit-status 'has("command")' <<< "$1" > /dev/null; then
        cat << 'EOF'
import PackagePlugin

@main struct Stub: CommandPlugin {
  func performCommand(context: PluginContext, arguments: [String]) throws {}
}
EOF
    else
        cat << 'EOF'
import PackagePlugin

@main struct Stub: BuildToolPlugin {
  func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] { [] }
}
EOF
    fi
}

# swiftpmStubTargets <package directory>
swiftpmStubTargets() {
    local dir=$1 manifest target name type path resource dependency
    manifest=$(swift package --disable-sandbox dump-package --package-path "$dir")

    while IFS= read -r target; do
        name=$(jq --raw-output '.name' <<< "$target")
        type=$(jq --raw-output '.type' <<< "$target")
        path=$(jq --raw-output '.path // ""' <<< "$target")
        if [ -z "$path" ]; then
            case $type in
                test) path=Tests/$name ;;
                plugin) path=Plugins/$name ;;
                *) path=Sources/$name ;;
            esac
        fi
        path=$dir/$path

        case $type in
            # binary targets aren't built, system library targets only have the
            # module map, which is kept
            binary | system) continue ;;
        esac

        mkdir -p "$path"
        case $type in
            executable | macro | snippet) touch "$path/main.swift" ;;
            plugin) swiftpmStubPlugin "$(jq --compact-output '.pluginCapability' <<< "$target")" > "$path/Stub.swift" ;;
            *) touch "$path/Stub.swift" ;;
        esac

        # SwiftPM fails on missing resources
        while IFS= read -r -d '' resource; do
            mkdir -p "$path/$resource"
        done < <(jq --raw-output0 '.resources // [] | .[].path' <<< "$target")
    done < <(jq --compact-output '.targets[]' <<< "$manifest")

    jq --raw-output0 '.dependencies[] | select(.fileSystem) | .fileSystem[].path' <<< "$manifest" | while IFS= read -r -d '' dependency; do
        swiftpmStubTargets "$dependency"
    done
}
