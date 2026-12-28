{
  buildPackages,
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "edb-context-viewer";
  version = "0.21.6";

  src = fetchFromGitHub {
    owner = "agnishcc";
    repo = "pi-extention-monorepo";
    tag = "v${finalAttrs.version}";
    hash = "sha256-b5XUpL34vXNXrymzFq9X148LKaqa2ggxl5qI8j6niLs=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-ZRtUFSjWgNl8LbEmWtDtMOKthRJ4XNLqtVKCr8dTOG0=";

  postPatch = ''
    # build/install only the toplevel package we're interested in, not `*`
    substituteInPlace package.json \
      --replace-fail '"packages/*"' '"packages/edb-context-viewer"'

    # fix entrypoint so Pi names this `"edb-context-viewer"` -- not `"edb-context-viewer/src"`
    # upstream already ships a trampoline in src, they just don't install it or mention it from package.json.
    substituteInPlace packages/edb-context-viewer/package.json \
      --replace-fail '"./src/index.ts"'  '"./index.ts"'
    ${lib.getExe buildPackages.jq} \
      '.files = .files + ["index.ts"]' \
      packages/edb-context-viewer/package.json \
      | ${lib.getExe buildPackages.sponge} packages/edb-context-viewer/package.json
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
