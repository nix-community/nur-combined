# Helpers for the packages that build against the host's Xcode instead of
# stdenv's Apple SDK.
#
# The xcodebuild packages keep the sandbox and admit what Xcode's tools read and
# the mach services they talk to (`base` / `withMetalToolchain`); the deny rule
# keeps Homebrew (`/usr/local` on Intel, `/opt/homebrew` on Apple Silicon) and
# MacPorts out of reach. The Flutter packages driving
# shared/darwin-xcode-shim.sh turn the sandbox off instead.
#
#   let
#     xcodeSandbox = import ../../../shared/xcode-sandbox.nix;
#   in
#   stdenvNoCC.mkDerivation {
#     sandboxProfile = xcodeSandbox.base;
#     buildPhase = ''
#       runHook preBuild
#       ${xcodeSandbox.envWithPath}
#       xcodebuild ...
#     '';
#   }
#
# Pick `withMetalToolchain` when the build compiles Metal or an Icon Composer
# icon: Xcode mounts that separately downloaded toolchain through a service
# under /var/run and an asset under /System/Library/AssetsV2.
let
  base = ''
    (allow file-read* file-write* process-exec mach-lookup)
    (deny file-read* file-write* process-exec mach-lookup
      (subpath "/usr/local")
      (subpath "/opt/homebrew")
      (subpath "/opt/local")
      (with no-log))
  '';

  metalToolchain = ''
    (allow file-read* process-exec (subpath "/var/run/com.apple.security.cryptexd"))
    (allow file-read* process-exec (subpath "/private/var/run/com.apple.security.cryptexd"))
    (allow file-read* (subpath "/System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain"))
  '';

  # Select the host developer directory. A DEVELOPER_DIR with an xcodebuild in
  # it wins (e.g. an Xcode beta); anything else, including the nixpkgs Apple SDK
  # some builders export, is ignored in favour of xcode-select, like nixpkgs'
  # macvim. The path is not fixed to /Applications/Xcode.app.
  developerDir = ''
    if [ -z "''${DEVELOPER_DIR:-}" ] || [ ! -x "''${DEVELOPER_DIR:-}/usr/bin/xcodebuild" ]; then
      # xcode-select reports $DEVELOPER_DIR when it is set, so clear it.
      DEVELOPER_DIR=$(DEVELOPER_DIR= /usr/bin/xcode-select -p 2>/dev/null || true)
    fi
    if [ -z "''${DEVELOPER_DIR:-}" ] || [ ! -x "$DEVELOPER_DIR/usr/bin/xcodebuild" ]; then
      echo "error: no Xcode found; install Xcode, point xcode-select at it, or set DEVELOPER_DIR" >&2
      exit 1
    fi
    export DEVELOPER_DIR
  '';

  # Give Foundation a home it can write to (it resolves the home directory from
  # the account database, which points at /var/empty in a build), and drop
  # stdenv's SDK and toolchain variables so the host clang/swift does not inherit
  # the Nix compiler, its SDK or its -I/-L flags. `LD=ld` in particular makes
  # xcodebuild invoke ld directly while still passing clang's -Xlinker flags.
  env = ''
    ${developerDir}
    export CFFIXED_USER_HOME=$HOME
    case "''${SDKROOT:-}" in
      /nix/store/*) unset SDKROOT ;;
    esac
    unset NIX_ENFORCE_PURITY NIX_CFLAGS_COMPILE NIX_LDFLAGS NIX_CC NIX_CXX LD CC CXX OBJC OBJCXX
  '';

  # `env` plus a PATH that reaches Xcode's tools ahead of stdenv's stubs (xcrun,
  # actool, codesign), for the phases that call those tools by name.
  envWithPath = env + ''
    export PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin''${PATH:+:$PATH}"
  '';

  # Xcode attaches the separately downloaded Metal toolchain as a disk image
  # inside $HOME, and some builds mount it somewhere of their own. Left
  # attached, a mount keeps Nix from deleting the build directory, so detach on
  # exit, also on failure:
  #
  #   ${detachMetalToolchain}
  #   trap detach_metal_toolchain EXIT
  #
  # Pass extra mountpoints as arguments, e.g.
  # `trap 'detach_metal_toolchain "$metal_mount"' EXIT`.
  detachMetalToolchain = ''
    detach_metal_toolchain() {
      for mountpoint in "$@" "$HOME"/Library/Developer/DVTDownloads/MetalToolchain/mounts/*; do
        [ -d "$mountpoint" ] || continue
        /usr/bin/hdiutil detach -quiet "$mountpoint" || true
      done
    }
  '';
in
{
  inherit
    base
    detachMetalToolchain
    developerDir
    env
    envWithPath
    ;
  withMetalToolchain = base + metalToolchain;
}
