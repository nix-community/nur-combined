{
  lib,
  pkgs,
  fetchFromGitHub,
}:

let
  # This package tracks upstream's default branch instead of releases: PiG moves
  # fast and the daily update run picks up every new commit. Only the pin lives
  # here; the build recipe comes from upstream's own nix/package.nix, evaluated
  # against our nixpkgs (see docs/adding-packages.md).
  rev = "a055deee3db426a51148bbd8d655e0e3af44b5b1";
  date = "2026-12-03";

  src = fetchFromGitHub {
    owner = "MichaelKinsy";
    repo = "PiG";
    inherit rev;
    hash = "sha256-6svK/cCqsViuVZsJD+ynUNcP9Q/kFx+jWyUIVL0muQs=";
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
