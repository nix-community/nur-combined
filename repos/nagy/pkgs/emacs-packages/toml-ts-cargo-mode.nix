{ pkgs, ... }:
(builtins.getFlake "github:nagy/toml-ts-cargo-mode/ce8e40ee38be540fa73f747329ad42bf4a2f1861")
.packages.${pkgs.stdenv.hostPlatform.system}.toml-ts-cargo-mode
