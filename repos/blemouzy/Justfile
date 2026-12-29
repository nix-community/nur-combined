_default:
    @just --list

build:
    nix shell -f '<nixpkgs>' nix-build-uncached -c nix-build-uncached ci.nix -A cacheOutputs

shell:
    nix shell nixpkgs#nix-update

update: update-bb-imager update-dtsfmt update-envoluntary update-potracer update-supernotelib

update-bb-imager:
    nix-update --flake bb-imager

update-dtsfmt:
    nix-update --flake dtsfmt

update-envoluntary:
    nix-update --flake envoluntary

update-potracer:
    nix-update --flake potracer

update-supernotelib:
    nix-update --flake supernotelib
