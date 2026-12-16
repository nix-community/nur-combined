{
  lib,
  stdenvNoCC,
  fetchurl,
  nix-update-script,
}:
{
  owner,
  repo,
  tag,
  assets,
  attrPath ? null,
  extraUpdateArgs ? [ ],
  githubReleasesLimit ? 100,
  system ? stdenvNoCC.hostPlatform.system,
}:
let
  srcs = lib.mapAttrs (
    _:
    { asset, hash }:
    fetchurl {
      url = "https://github.com/${owner}/${repo}/releases/download/${tag}/${asset}";
      inherit hash;
    }
  ) assets;
  platforms = builtins.attrNames assets;
  customDepPassthru = lib.mapAttrs' (sys: drv: lib.nameValuePair "src-${sys}" drv) srcs;
  customDepArgs = lib.concatMap (sys: [
    "--custom-dep"
    "src-${sys}"
  ]) platforms;
in
{
  src = srcs.${system} or (builtins.head (builtins.attrValues srcs));
  inherit srcs platforms;
  passthru =
    customDepPassthru
    // lib.optionalAttrs (attrPath != null) {
      updateScript = nix-update-script {
        inherit attrPath;
        extraArgs = [
          "-f"
          "."
          "--use-github-releases"
          "--github-releases-limit"
          (toString githubReleasesLimit)
          "--no-src"
        ]
        ++ customDepArgs
        ++ extraUpdateArgs;
      };
    };
}
