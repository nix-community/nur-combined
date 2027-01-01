{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchYarnDeps,
  nodejs,
  yarn,
  yarnConfigHook,
  fixup-yarn-lock,
  makeWrapper,
  writableTmpDirAsHomeHook,
  nix,
  nix-update,
  python3,
  writeShellApplication,
  runCommand,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "prepack-revived";
  version = "0.2.55-alpha.0-unstable-2026-11-05";

  src = fetchFromGitHub {
    owner = "jlongster";
    repo = "prepack-revived";
    rev = "81b06dbfcf17f4c8229b9b00c321ae2eb94ae875";
    hash = "sha256-HsNDhGGx7rqo0KCp8l+BIVpcDA3AerGhh0TXEvc+wrc=";
  };

  offlineCache = fetchYarnDeps {
    yarnLock = builtins.toFile "prepack-revived-yarn.lock" (
      builtins.replaceStrings
        [
          "http://registry.npmjs.org/"
          "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44#1377e9a56faa1e70aaa6341e96daa8078f2244e3"
          ''
            "@babel/parser@^7.0.0":
              version "7.0.0"
              resolved "https://registry.yarnpkg.com/@babel/parser/-/parser-7.0.0.tgz#697655183394facffb063437ddf52c0277698775"
          ''
        ]
        [
          "https://registry.npmjs.org/"
          "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44"
          ''
            "@babel/parser@^7.0.0":
              version "7.28.5"
              resolved "https://registry.yarnpkg.com/@babel/parser/-/parser-7.28.5.tgz#0b0225ee90362f030efd644e8034c99468893b08"
          ''
        ]
        (builtins.readFile "${finalAttrs.src}/yarn.lock")
    );
    hash = "sha256-FBJgk7P2NCVAM4MkLhIpezDePgjKkAqQCP6p1rX7qwM=";
  };

  patches = [
    ./patches/update-babel-parser.patch
    ./patches/parse-modern-modules.patch
    ./patches/residualize-async-calls.patch
  ];

  postPatch = ''
    # Normalize legacy registry URLs for offline dependency fetching.
    substituteInPlace yarn.lock \
      --replace-fail "http://registry.npmjs.org/" "https://registry.npmjs.org/" \
      --replace-fail \
        "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44#1377e9a56faa1e70aaa6341e96daa8078f2244e3" \
        "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44"

    # These Node-only paths are unused by Prepack's browser bundle.
    substituteInPlace webpack.config.js \
        --replace-fail '  parallelism: 1,' '  node: { fs: "empty", child_process: "empty" },
    parallelism: 1,'
  '';

  nativeBuildInputs = [
    nodejs
    yarn
    yarnConfigHook
    fixup-yarn-lock
    makeWrapper
    writableTmpDirAsHomeHook
  ];
  yarnOfflineCache = finalAttrs.offlineCache;
  dontYarnInstallDeps = true;

  env.NODE_OPTIONS = "--openssl-legacy-provider";

  buildPhase = ''
    runHook preBuild
    cp -R "${finalAttrs.offlineCache}" "$TMPDIR/yarn-offline-cache"
    chmod -R u+w "$TMPDIR/yarn-offline-cache"
    fixup-yarn-lock yarn.lock
    yarn config --offline set yarn-offline-mirror "$TMPDIR/yarn-offline-cache"
    yarn --offline --frozen-lockfile --ignore-engines install
    patchShebangs node_modules
    yarn --offline build-prepack
    NODE_OPTIONS=--openssl-legacy-provider yarn --offline webpack-cli
    yarn --offline build-scripts
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/prepack-revived" "$out/bin"
    cp -R bin lib node_modules package.json "$out/libexec/prepack-revived/"
    makeWrapper ${nodejs}/bin/node "$out/bin/prepack" \
      --add-flags "--stack_size=10000" \
      --add-flags "$out/libexec/prepack-revived/bin/prepack.js"
    makeWrapper ${nodejs}/bin/node "$out/bin/prepack-repl" \
      --add-flags "$out/libexec/prepack-revived/bin/prepack-repl.js"
    runHook postInstall
  '';

  # Darwin's generic fixup hook calls patchelf, which is unavailable here.
  # Build scripts and generated wrappers already use Nix store interpreters.
  dontFixup = stdenv.hostPlatform.isDarwin;

  doCheck = false;

  passthru = {
    inherit (finalAttrs) offlineCache;
    tests.prepack-modern-syntax =
      runCommand "prepack-revived-test-modern-syntax"
        {
          nativeBuildInputs = [
            nodejs
            finalAttrs.finalPackage
          ];
        }
        ''
          cat > input.mjs <<'EOF'
          import { join as j } from "path";
          class C { #x = 1; has(o) { return #x in o; } }
          async function entry() { return await Promise.resolve(1); }
          const meta = import.meta.url;
          const dyn = () => import("node:os");
          entry();
          console.log(j, C, meta, dyn);
          EOF

          prepack input.mjs --out out.js
          node --check out.js
          grep -F 'require("path")' out.js
          grep -F '__prepack_private_in' out.js
          grep -F '__prepack_import_meta' out.js
          grep -F '__prepack_dynamic_import' out.js
          grep -F 'await Promise.resolve(1)' out.js
          touch $out
        '';
    updateScript = writeShellApplication {
      name = "update-prepack-revived";
      runtimeInputs = [
        nix-update
        nix
        python3
      ];
      text = ''
        set -eu
        export UPDATE_NIX_ATTR_PATH="prepack-revived"
        nix-update --flake --version=branch prepack-revived "$@"

        # Upstream has no tags, so nix-update falls back to a 0 base version.
        # Restore the base version from package.json instead.
        src=$(nix build .#prepack-revived.src --no-link --print-out-paths)
        python3 - "$src" by-name/pr/prepack-revived/package.nix <<'PY'
        import json, pathlib, re, sys
        src = pathlib.Path(sys.argv[1])
        pkg = pathlib.Path(sys.argv[2])
        base = json.loads((src / "package.json").read_text())["version"]
        text = pkg.read_text()
        text, count = re.subn(
            r'(?m)^  version = "[^"]*-unstable-([0-9-]+)";',
            rf'  version = "{base}-unstable-\1";',
            text,
            count=1,
        )
        if count != 1:
            raise SystemExit("could not restore base version")
        pkg.write_text(text)
        PY
      '';
    };
  };

  meta = {
    description = "Execute JavaScript bundles and serialize their state for fast restoration";
    homepage = "https://github.com/jlongster/prepack-revived";
    license = lib.licenses.bsd3;
    mainProgram = "prepack";
    platforms = lib.platforms.unix;
  };
})
