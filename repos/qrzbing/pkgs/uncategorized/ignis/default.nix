{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  fetchurl,
  nodejs_22,
  makeWrapper,
  gzip,
  curl,
}:

let
  obsidianVersion = "1.15.1";

  obsidianAsar = fetchurl {
    url = "https://github.com/obsidianmd/obsidian-releases/releases/download/v${obsidianVersion}/obsidian-${obsidianVersion}.asar.gz";
    hash = "sha256-P2gIwUIEBjNJ1aelm58vY3lYBj+oXu6+dn4T4G0xTA8=";
  };
in
buildNpmPackage (finalAttrs: {
  pname = "ignis";
  version = "0-unstable-2026-12-18";

  src = fetchFromGitHub {
    owner = "qrzbing";
    repo = "ignis";
    rev = "dfe11055bcf5f7ce92a3fd3bfc8cc8e42878f171";
    hash = "sha256-zxibRMjRxwlX8c6rw6bLHbCyzVZ0AhkjUQMFwt++Or8=";
  };

  nodejs = nodejs_22;
  npmDepsHash = "sha256-CD6JRaCHmaq6kC9HBrzRja733DvMVXAnqmw3Ste8kbQ=";
  npmFlags = [ "--ignore-scripts" ];
  npmRebuildFlags = [ "--ignore-scripts" ];
  npmInstallFlags = [ "--ignore-scripts" ];

  IGNIS_BUILD = builtins.substring 0 7 finalAttrs.src.rev;

  nativeBuildInputs = [
    gzip
    makeWrapper
  ];

  disallowedReferences = [
    finalAttrs.npmDeps
  ];

  preBuild = ''
    pinned="$(sed -n 's/^ENV IGNIS_OBSIDIAN_PIN=//p' apps/ignis-server/Dockerfile)"
    if [ "$pinned" != "${obsidianVersion}" ]; then
      echo "ERROR: Ignis pins Obsidian $pinned, but package bundles ${obsidianVersion}" >&2
      exit 1
    fi
  '';

  installPhase = ''
    runHook preInstall

    app="$out/lib/ignis"
    mkdir -p "$app" "$out/bin"

    # Extract pinned Obsidian assets ahead of pruning node_modules.
    # obsidian-headless is intentionally not installed.
    gzip -dc "${obsidianAsar}" > "$TMPDIR/obsidian.asar"
    ./node_modules/.bin/asar extract "$TMPDIR/obsidian.asar" "$app/obsidian-app"
    rm -f "$TMPDIR/obsidian.asar"
    printf '%s\n' "${obsidianVersion}" > "$app/obsidian-app/.obsidian-version"

    # Copy prebuilt browser bundles before dropping build-only workspaces so
    # npm prune strips Astro/Starlight/Svelte/esbuild/native docs dependencies.
    mkdir -p "$app/packages/shim/dist" "$app/packages/ui/dist"
    cp packages/shim/dist/shim-loader.js "$app/packages/shim/dist/"
    cp packages/ui/dist/ignis-ui.js "$app/packages/ui/dist/"

    rm -rf apps/docs packages/ui packages/shim packages/bridge packages/services
    npm prune --omit=dev --ignore-scripts

    cp package.json package-lock.json "$app/"
    mkdir -p "$app/packages/server-core" "$app/apps/ignis-server"
    cp packages/server-core/package.json "$app/packages/server-core/"
    cp apps/ignis-server/package.json "$app/apps/ignis-server/"

    cp -r node_modules "$app/"
    rm -rf "$app/node_modules/@ignis/docs" \
      "$app/node_modules/@ignis/ui" \
      "$app/node_modules/@ignis/shim" \
      "$app/node_modules/@ignis/bridge" \
      "$app/node_modules/@ignis/services"

    cp -r apps/ignis-server/server "$app/apps/ignis-server/"
    cp -r images "$app/"
    cp -r packages/server-core/src "$app/packages/server-core/"

    # Drop unit test files from runtime payload.
    find "$app/apps/ignis-server/server" "$app/packages/server-core/src" \
      -type f -name '*.test.*' -delete

    patchShebangs --build "$app"

    makeWrapper "${nodejs_22}/bin/node" "$out/bin/ignis" \
      --add-flags "$app/apps/ignis-server/server/index.js" \
      --set-default NODE_ENV production \
      --set-default OBSIDIAN_ASSETS_PATH "$app/obsidian-app" \
      --run 'export DATA_ROOT="''${DATA_ROOT:-''${XDG_DATA_HOME:-$HOME/.local/share}/ignis}" VAULT_ROOT="''${VAULT_ROOT:-$PWD/vaults}"'

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ curl ];
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    tmp="$(mktemp -d)"
    mkdir -p "$tmp/vaults/testvault/.obsidian/plugins/demo/assets" "$tmp/data"
    printf 'self.ok = true;' > "$tmp/vaults/testvault/.obsidian/plugins/demo/assets/worker.js"

    port="$(${nodejs_22}/bin/node -e '
      const net = require("net");
      const s = net.createServer();
      s.listen(0, "127.0.0.1", () => {
        console.log(s.address().port);
        s.close();
      });
    ')"

    HOST="127.0.0.1" \
    PORT="$port" \
    VAULT_ROOT="$tmp/vaults" \
    DATA_ROOT="$tmp/data" \
    "$out/bin/ignis" >"$tmp/ignis.log" 2>&1 &
    pid=$!
    trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; rm -rf "$tmp"' EXIT

    ready=0
    for _ in $(seq 1 50); do
      if curl -fsS "http://127.0.0.1:$port/api/version" > "$tmp/version.json" 2>/dev/null; then
        ready=1
        break
      fi
      sleep 0.2
    done
    if [ "$ready" -ne 1 ]; then
      cat "$tmp/ignis.log" >&2
      exit 1
    fi

    grep -F "http://127.0.0.1:$port" "$tmp/ignis.log"
    grep -F '"obsidianVersion":"${obsidianVersion}"' "$tmp/version.json"
    test "$(curl -fsS "http://127.0.0.1:$port/vault-files/testvault/.obsidian/plugins/demo/assets/worker.js")" = "self.ok = true;"
    curl -fsS "http://127.0.0.1:$port/shim-loader.js" -o "$tmp/shim-loader.js"
    grep -q '"/vault-files/"' "$tmp/shim-loader.js"
    curl -fsS "http://127.0.0.1:$port/" -o "$tmp/index.html"
    grep -q "shim-loader.js" "$tmp/index.html"

    kill "$pid"
    wait "$pid" || true
    trap - EXIT
    rm -rf "$tmp"

    runHook postInstallCheck
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "Self-hosted browser-based Obsidian client without obsidian-headless";
    homepage = "https://github.com/Nystik-gh/ignis";
    license = with lib.licenses; [
      agpl3Only
      # Bundled Obsidian client assets (obsidian-1.15.1.asar.gz)
      unfree
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
    ];
    mainProgram = "ignis";
    platforms = lib.platforms.linux;
  };
})
