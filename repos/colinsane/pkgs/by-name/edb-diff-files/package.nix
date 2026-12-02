{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "edb-diff-files";
  version = "0.21.5";

  src = fetchFromGitHub {
    owner = "agnishcc";
    repo = "pi-extention-monorepo";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Z4vIJJ4MYMuKVm75fn4Bn5CCuWbpN8m6EmGvjFQzqec=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-JY8NvF2UxWX+0QmKz94ZxoKeA/TnWHxIoVoK83ln9+4=";

  # build/install only the toplevel package we're interested in, not `*`
  postPatch = ''
    substituteInPlace package.json \
      --replace-fail '"packages/*"' '"packages/edb-diff-files"'
  '';
  # fix dangling symlinks from node_modules/@agnishc/edb-xyz -> package/edb-xyz.
  postInstall = ''
    rm $out/node_modules/@agnishc/{edb-diff-files,edb-protocol}
    cp -R packages/{edb-diff-files,edb-protocol} $out/node_modules/@agnishc
  '';

  npmWorkspace = "packages/edb-diff-files";
  dontNpmBuild = true; # package.json defines no build script

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A Pi CLI extension that tracks every file the agent touches during a session and shows them in a live widget above the editor. Opens a full-screen diff viewer on demand.";
    homepage = "https://github.com/agnishcc/pi-extention-monorepo/tree/main/packages/edb-diff-files#readme";
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
