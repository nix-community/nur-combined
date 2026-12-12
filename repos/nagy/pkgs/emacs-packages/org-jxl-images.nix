{ pkgs, ... }:
(builtins.getFlake "github:nagy/org-jxl-images.el/3f612bcb840dde90edb08ca2d057b912f809c776")
.packages.${pkgs.stdenv.hostPlatform.system}.org-jxl-images
