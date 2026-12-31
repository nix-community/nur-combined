{
  lib,
  niri,
  fetchFromGitHub,
}:
let
  rev = "5fbb05516f3d67e0e8632e447acb96b77a27bceb";
in
assert lib.assertMsg (
  niri.version == "26.12"
) "Upstream niri is now ${niri.version}; rebase wrvsrx/niri onto the new release.";
niri.overrideAttrs (
  final: old: {
    version = "26.12-unstable-2026-12-30";
    src = fetchFromGitHub {
      owner = "wrvsrx";
      repo = "niri";
      inherit rev;
      hash = "sha256-0LyWG8SqAYb/tXG36pW3W4SuXkN5RDky62DhjLKNpcg=";
    };
    cargoHash = "sha256-GlP/o9r1b2xsgH7Op26+zRV5KLZIFfyKJ64Tbe/GRT0=";
    env = old.env // {
      NIRI_BUILD_COMMIT = rev;
      NIRI_BUILD_VERSION_STRING = "${final.version} (${rev})";
    };
    meta = old.meta // {
      changelog = "https://github.com/wrvsrx/niri/commits/${rev}/";
    };
  }
)
