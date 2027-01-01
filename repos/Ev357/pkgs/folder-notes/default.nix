{
  lib,
  pkgs,
  ...
}:
pkgs.buildNpmPackage rec {
  pname = "folder-notes";
  version = "1.8.33";

  src = pkgs.fetchFromGitHub {
    owner = "LostPaul";
    repo = "obsidian-folder-notes";
    rev = version;
    sha256 = "sha256-yCU0nsZYwCzJBbIsxSa0TA0/01MREudMF6UF9AunmUE=";
    fetchSubmodules = true;
  };

  npmDepsHash = "sha256-B48TWJ4SrOT37x0+kpR7WQUYbTl7sCD6PK3XAhJJYTM=";

  npmFlags = [
    "--ignore-scripts"
    "--legacy-peer-deps"
  ];

  buildPhase =
    # bash
    ''
      runHook preBuild
      node esbuild.config.mjs production
      runHook postBuild
    '';

  installPhase =
    # bash
    ''
      mkdir -p $out/
      cp main.js styles.css $out/
      cp manifest-beta.json $out/manifest.json
    '';

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = 1;
  };

  meta = {
    description = "Create notes within folders that can be accessed without collapsing the folder, similar to the functionality offered in Notion.";
    homepage = "https://lostpaul.github.io/obsidian-folder-notes";
    changelog = "https://github.com/LostPaul/obsidian-folder-notes/releases/tag/${version}";
    license = lib.licenses.agpl3Only;
  };
}
