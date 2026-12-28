{
  lib,
  neovim-unwrapped,
  fetchFromGitHub,
}:

assert lib.assertMsg (neovim-unwrapped.version == "0.13.0")
  "Upstream neovim-unwrapped is now ${neovim-unwrapped.version}; rebase wrvsrx/neovim onto the new release.";
neovim-unwrapped.overrideAttrs (
  finalAttrs: oldAttrs:
  let
    versionSuffix = lib.removePrefix "0.13.0" finalAttrs.version;
  in
  {
    version = "0.13.0+editor-fixes.9";
    __intentionallyOverridingVersion = true;
    src = fetchFromGitHub {
      owner = "wrvsrx";
      repo = "neovim";
      tag = finalAttrs.version;
      hash = "sha256-TK59+xjn/zbW02mAbRbak+poRkfsrcsdu4Y6BvLEmaU=";
    };

    postPatch = (oldAttrs.postPatch or "") + ''
      substituteInPlace CMakeLists.txt \
        --replace-fail 'set(NVIM_VERSION_PRERELEASE "")' \
        'set(NVIM_VERSION_PRERELEASE "${versionSuffix}")'
    '';
  }
)
