{
  lib,
  stdenv,
  callPackage,
  importFlake ? import ../../lib/import-flake.nix,
  source ? callPackage ./source.nix { },
  githubReleaseUpdater ? callPackage ../../lib/github-release-updater.nix { },
}:

let
  # Keep the release's toolchain and tests even when the caller updates nixpkgs.
  upstream = importFlake source.src;

  platforms = [
    "x86_64-linux"
    "aarch64-linux"
  ];
  # Let NUR inspect meta.platforms even on systems without an upstream output.
  system =
    if lib.elem stdenv.hostPlatform.system platforms then
      stdenv.hostPlatform.system
    else
      "x86_64-linux";
  components = upstream.packages.${system};
in
components.default.overrideAttrs (old: {
  passthru = old.passthru // {
    inherit components;
    inherit (source) src;
    packagingSource = source.src;
    updateScript = [
      (lib.getExe githubReleaseUpdater)
      "--owner"
      "DeterminateSystems"
      "--repo"
      "nix-src"
      "--attribute"
      "determinate-nix"
      "--tag-pattern"
      "v(\\d+\\.\\d+\\.\\d+)"
      "--"
      "--file=pkgs/determinate-nix/update.nix"
      "--override-filename=pkgs/determinate-nix/source.nix"
    ];
  };

  meta = old.meta // {
    description = "Nix package manager for teams of any size";
    homepage = "https://github.com/DeterminateSystems/nix-src";
    changelog = "https://github.com/DeterminateSystems/nix-src/releases/tag/v${source.version}";
    inherit platforms;
    maintainers = [ lib.maintainers.merrkry ];
  };
})
