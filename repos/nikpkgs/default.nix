# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
  lib  ? pkgs.lib,
}:
let
  # Helper functions
  myLib = import ./lib { inherit pkgs; };
  sources = myLib.nvfetcherLoader ./_sources/generated.nix;
  pkgsAarch64 = if pkgs.stdenv.hostPlatform.system == "aarch64-linux" then pkgs else pkgs.pkgsCross.aarch64-multiplatform;

  # Kernel
  patchedKernel = pkgsAarch64.callPackage ./pkgs/linux-tvbox-sbc-patched { };
in
{
  # Alphabetical sorting
  amdgpu-clocks = pkgs.callPackage ./pkgs/amdgpu-clocks { };
  avahi2dns = pkgs.callPackage ./pkgs/avahi2dns { };
  cockpit-podman = pkgs.callPackage ./pkgs/cockpit-podman { inherit sources; };
  inotify-consumers = pkgs.callPackage ./pkgs/inotify-consumers { };
  libva-v4l2-request = pkgs.callPackage ./pkgs/libva-v4l2-request { };
  llama-cpp-vulkan-prism = pkgs.callPackage ./pkgs/llama-cpp-vulkan-prism { };
  netsed-quiet = pkgs.callPackage ./pkgs/netsed { };
  overlayfs-tools = pkgs.callPackage ./pkgs/overlayfs-tools { };
  plank-themes = pkgs.callPackage ./pkgs/plank-themes { };
  pw_wp_bluetooth_rpi_speaker = pkgs.callPackage ./pkgs/pw_wp_bluetooth_rpi_speaker { };
  qemu-3dfx = pkgs.callPackage ./pkgs/qemu-3dfx { };
  linux-tvbox-sbc-patched = patchedKernel;
  linux-tvbox-sbc-patched-dev = patchedKernel.dev;
  linux-tvbox-sbc-patched-modules = patchedKernel.modules;
}
