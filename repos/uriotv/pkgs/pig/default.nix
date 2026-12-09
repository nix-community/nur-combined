{ pkgs }:

let
  # This package tracks upstream's default branch instead of releases: PiG moves
  # fast and the daily update run picks up every new commit. Only the pin lives
  # here; the build recipe comes from upstream's own nix/package.nix, evaluated
  # against our nixpkgs (see docs/adding-packages.md).
  rev = "2a218afe4a9c7238c83a20c1886eac9ae3e8a412";
  date = "2026-12-09";

  # The recipe is imported during evaluation, so fetching it must not require
  # building a derivation. Otherwise even nix-update of another package can fail
  # on a cold runner when evaluating the flake's package list.
  src = builtins.fetchTarball {
    url = "https://github.com/MichaelKinsy/PiG/archive/${rev}.tar.gz";
    sha256 = "sha256-wdeS6qkqlc3eZ62vNFXYcDc0ptucEAv2GQ7dP1do3J4=";
  };

  # `make set-version` writes this constant on a release; on a development commit
  # it still holds the release line the commit belongs to, so the version follows
  # upstream without this file needing to know the next release number.
  releaseVersion = builtins.head (
    builtins.match ".*\nconst PigVersion = \"([^\"]+)\"\n.*"
      (builtins.readFile (src + "/internal/coding/pigversion/pigversion.go"))
  );

  # No upstream tag identifies a random commit, so the commit date does it, in
  # the same shape as the repository's other branch-tracking packages.
  version = "${releaseVersion}-unstable-${date}";
in
(pkgs.callPackage "${src}/nix/package.nix" {
  # Upstream asks for buildGo127Module. nixpkgs exposes that attribute only while
  # 1.27 is not the default Go; when it is, buildGoModule *is* 1.27.
  buildGo127Module = pkgs.buildGo127Module or pkgs.buildGoModule;

  # Stamped into `pig version` by upstream's ldflags.
  inherit rev;
}).overrideAttrs (_: {
  # Upstream names the output after its release line; the date suffix is ours.
  name = "pig-${version}";
  inherit version;
})
