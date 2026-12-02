{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "edb-context-viewer";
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
      --replace-fail '"packages/*"' '"packages/edb-context-viewer"'
  '';
  # fix dangling symlinks from node_modules/@agnishc/edb-xyz -> package/edb-xyz.
  postInstall = ''
    rm $out/node_modules/@agnishc/{edb-context-viewer,edb-protocol}
    cp -R packages/{edb-context-viewer,edb-protocol} $out/node_modules/@agnishc
  '';

  npmWorkspace = "packages/edb-context-viewer";
  dontNpmBuild = true; # package.json defines no build script

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pi CLI extension for inspecting the full LLM context. A single command opens a tabbed overlay where you can explore token usage, the system prompt, tool definitions, messages, and the complete context -- all in one place.";
    homepage = "https://github.com/agnishcc/pi-extention-monorepo/tree/main/packages/edb-context-viewer#readme";
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
