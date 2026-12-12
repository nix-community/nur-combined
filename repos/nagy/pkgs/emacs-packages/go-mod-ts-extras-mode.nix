{ pkgs, ... }:
(builtins.getFlake "github:nagy/go-mod-ts-extras-mode/c6666521ca8b74b5eb6431eaa56eb1447c9be61e")
.packages.${pkgs.stdenv.hostPlatform.system}.go-mod-ts-extras-mode
