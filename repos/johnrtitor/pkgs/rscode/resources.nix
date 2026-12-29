{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpm_12,
  pnpmConfigHook,
  nodejs_24,
  node-gyp,
  bun,
  python3,
  jq,
  unzip,
  ripgrep,
  krb5,
  pcre2,
  autoPatchelfHook,
  src,
  vscodeSrc,
  version,
  vscodeVersion,
}:

let
  inherit (stdenv.hostPlatform) node system;
  target = "${node.platform}-${node.arch}";
  sources = lib.importJSON ./sources.json;
  tsrs = fetchurl sources.tsrs.${system};
  builtinExtensions = map fetchurl sources.extensions.${system};
  typescriptSrc = fetchFromGitHub {
    inherit (sources.typescript)
      owner
      repo
      rev
      hash
      ;
  };

  pnpmArgs = {
    src = vscodeSrc;
    version = vscodeVersion;
    pnpm = pnpm_12;
    fetcherVersion = 5;
  };
  fetchDeps = args: fetchPnpmDeps (pnpmArgs // args);

  # Skip optional agent binaries excluded from RSCode.
  trimAgents = ''
    sed -i -E '/^      .@(anthropic-ai\/claude-agent-sdk|microsoft\/copilot-sdk|openai\/codex)-(darwin|linux|win32)/d' pnpm-lock.yaml
  '';

  buildDeps = fetchDeps {
    pname = "rscode-build";
    sourceRoot = "source/build";
    hash = sources.pnpmDeps.buildHash;
  };
in
stdenv.mkDerivation {
  pname = "rscode-resources";
  inherit src version;

  pnpmDeps = fetchDeps {
    pname = "rscode";
    postPatch = trimAgents;
    hash = sources.pnpmDeps.rootHash;
  };

  nativeBuildInputs = [
    nodejs_24
    node-gyp
    pnpm_12
    pnpmConfigHook
    python3
    bun
    jq
    unzip
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = [
    krb5
    pcre2
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    stdenv.cc.cc.lib
  ];

  passthru = { inherit buildDeps; };

  pnpmRoot = "upstream";
  doCheck = false;

  postPatch = ''
    cp -R ${vscodeSrc} upstream
    chmod -R u+w upstream
    (cd upstream && ${trimAgents})

    # GNU cp lacks the macOS clone flag.
    substituteInPlace port/tools/build/build-exthost \
      --replace-fail "'-cR'" "'-R'"

    # Deterministic metadata / avoid git at build time.
    substituteInPlace port/tools/package/app-files.ts \
      --replace-fail '(await Bun.$`git rev-parse HEAD`.cwd(root).text()).trim()' '"v${version}"' \
      --replace-fail 'new Date()' 'new Date("1980-01-01T00:00:00Z")' \
      --replace-fail "notices += await crateNotices('treesitter');" ""

    # Avoid network clone of microsoft/TypeScript during TSRS client bundling.
    substituteInPlace port/tools/tsrs/package.ts \
      --replace-fail "async function fetchTypescript(dir: string) {" "$(printf 'async function fetchTypescript(dir: string) {\n\tif (existsSync(join(dir, '"'"'LICENSE.txt'"'"')) && existsSync(join(dir, '"'"'packages/vscode-typescript/src'"'"'))) return;')"
  '';

  buildPhase = ''
    runHook preBuild

    pnpmRoot=upstream/build
    pnpmDeps=${buildDeps}
    pnpmConfigHook

    export VSCODE_SRC="$PWD/upstream"
    export VSCODE_SKIP_NODE_VERSION_CHECK=1
    export NODE_OPTIONS=--max-old-space-size=8192
    export ELECTRON_SKIP_BINARY_DOWNLOAD=1
    export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1

    (
      cd upstream
      # Link Kerberos directly to avoid dlopen of Linux sonames on macOS.
      kerberos_gyp="$(find . -path '*/kerberos/binding.gyp' | head -1 || true)"
      if [ -n "$kerberos_gyp" ]; then
        substituteInPlace "$kerberos_gyp" \
          --replace-fail "'kerberos_use_rtld%': 'true'" "'kerberos_use_rtld%': 'false'" \
          --replace-fail "'-lgssapi_krb5'" "'-lgssapi_krb5', '-lcom_err'" \
          --replace-fail '"-arch x86_64",' "" || true
      fi

      rg_target="node_modules/@vscode/ripgrep-universal/bin/${target}/rg"
      if [ -d "$(dirname "$rg_target")" ] || mkdir -p "$(dirname "$rg_target")" 2>/dev/null; then
        install -Dm755 ${lib.getExe ripgrep} "$rg_target" || true
      fi

      pnpm run gulp compile-extensions compile-extension-media
    )

    bun port/tools/build/build-exthost

    install -Dm644 ${tsrs} "native/target/tsrs/${tsrs.name}"

    mkdir -p native/target/tsrs/typescript
    cp -R ${typescriptSrc}/packages native/target/tsrs/typescript/packages
    cp ${typescriptSrc}/LICENSE.txt ${typescriptSrc}/NOTICE.txt native/target/tsrs/typescript/

    cache="native/target/builtInExtensions-${target}"
    mkdir -p "$cache"
    for vsix in ${lib.escapeShellArgs builtinExtensions}; do
      rm -rf "$cache/_tmp-ext"
      unzip -q "$vsix" 'extension/*' -d "$cache/_tmp-ext"
      id=$(jq -r '.publisher + "." + .name' "$cache/_tmp-ext/extension/package.json")
      rm -rf "$cache/$id"
      mv "$cache/_tmp-ext/extension" "$cache/$id"
      rm -rf "$cache/_tmp-ext"
      printf '%s\n' "${target}" > "$cache/.$id.target"
    done

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    bun -e '
      import { buildProduct, copyAppFiles } from "./port/tools/package/app-files.ts";
      const product = await buildProduct();
      delete product.updateUrl;
      await Bun.write(process.env.out + "/product.json", JSON.stringify(product));
      await copyAppFiles(process.env.out, process.env.VSCODE_SRC + "/extensions", process.platform, process.arch);
    '

    # Build only shipped pnpm addons, letting binding.gyp select the platform targets.
    find "$out/node_modules/.pnpm" -name binding.gyp -printf '%h\n' | while IFS= read -r mod; do
      cd "$VSCODE_SRC/''${mod#"$out"/}"
      node-gyp rebuild
      find build/Release -maxdepth 1 -name '*.node' -exec install -Dm755 -t "$mod/build/Release" {} +
    done

    runHook postInstall
  '';
}
