# 这个文件描述本仓库的内容，返回一组 derivation。
# 特殊属性 `lib`、`overlays`、`nixosModules`、`homeModules`、`darwinModules`、
# `flakeModules` 会被 NUR 单独处理。
#
# 注意：不要在包里 `import <nixpkgs> {}`，一律从 pkgs 参数取依赖。
# pkgs 默认取 <nixpkgs>，这样可以直接写 `nix-build -A ximosong`。
{
  pkgs ? import <nixpkgs> { },
}:

{
  overlays.default = import ./overlay.nix;

  chromium-markdown-reader = pkgs.callPackage ./pkgs/chromium-markdown-reader { };
  yazi-everforest-medium = pkgs.callPackage ./pkgs/yazi-everforest-medium { };
  show-tray-items = pkgs.callPackage ./pkgs/show-tray-items { };
  ximosong = pkgs.callPackage ./pkgs/ximosong { };
}
