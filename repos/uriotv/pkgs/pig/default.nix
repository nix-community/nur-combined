{ pkgs }:

let
  # This package tracks upstream's default branch instead of releases: PiG moves
  # fast and the daily update run picks up every new commit. Only the pin lives
  # here; the build recipe comes from upstream's own nix/package.nix, evaluated
  # against our nixpkgs (see docs/adding-packages.md).
  rev = "5eb3d10d355d52f1293ecca4aa676362623fffb2";
  date = "2026-12-12";

  # Upstream's nix/package.nix keeps its own vendorHash, but it lags behind
  # their go.mod/go.sum bumps (main was unbuildable for days in December 2026).
  # The updater asks Nix for the module cache hash of this commit instead.
  vendorHash = "sha256-C8QKRuiiBvadAuOVci8BszQChH9BirfncfKesJPVQE8=";

  # The recipe is imported during evaluation, so fetching it must not require
  # building a derivation. Otherwise even nix-update of another package can fail
  # on a cold runner when evaluating the flake's package list.
  src = builtins.fetchTarball {
    url = "https://github.com/MichaelKinsy/PiG/archive/${rev}.tar.gz";
    sha256 = "sha256-sA4J4cVpilOMo6Cj17ksU7BI3W/TOnNYWPDltXjaY20=";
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
  buildGo127Module = args: (pkgs.buildGo127Module or pkgs.buildGoModule) (args // { inherit vendorHash; });

  # Stamped into `pig version` by upstream's ldflags.
  inherit rev;
}).overrideAttrs (_: {
  # Upstream names the output after its release line; the date suffix is ours.
  name = "pig-${version}";
  inherit version;
})
