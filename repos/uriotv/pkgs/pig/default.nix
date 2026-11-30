{
  pkgs,
  fetchFromGitHub,
}:

let
  # Only the pin lives here: upstream maintains the build recipe (nix/package.nix)
  # and we evaluate it against our own nixpkgs, so the runtime helpers, license
  # files and install checks come from them instead of a copy that drifts.
  # pkgs/pig/update.sh moves this pin; nix-update cannot (the version lives in the
  # fetched source, not in this repository).
  version = "0.9.0";

  src = fetchFromGitHub {
    owner = "MichaelKinsy";
    repo = "PiG";
    rev = "v${version}";
    hash = "sha256-7UobkB3FoyKp08yNYJI9kya+MUsb9aTP1xJA4cWXo1o=";
  };
in
pkgs.callPackage "${src}/nix/package.nix" {
  # Upstream asks for buildGo127Module. nixpkgs exposes that attribute only while
  # 1.27 is not the default Go; when it is, buildGoModule *is* 1.27.
  buildGo127Module = pkgs.buildGo127Module or pkgs.buildGoModule;

  # Stamped into `pig version` by upstream's ldflags.
  rev = "v${version}";
}
