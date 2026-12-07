# The npm package ships upstream's bundled CLI with runtime dependencies external
{
  lib,
  buildNpmPackage,
  makeWrapper,
  nodejs_24,
  ripgrep,
  source,
}: let
  pkgDir = "$out/lib/node_modules/@mzwing/devin-search-mcp";
in
  buildNpmPackage {
    pname = "devin-search-mcp";
    inherit (source) version npmDepsHash;

    # source.ts generates a private manifest depending on the published package, and its lock
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./package.json
        ./package-lock.json
      ];
    };

    nodejs = nodejs_24;

    nativeBuildInputs = [makeWrapper];

    dontNpmBuild = true;
    preferLocalBuild = true;

    # Packing the private manifest would ship nothing, so nest the resolved tree under pkgDir
    installPhase = ''
      runHook preInstall

      mkdir -p $(dirname ${pkgDir})
      mv node_modules/@mzwing/devin-search-mcp ${pkgDir}
      find node_modules -maxdepth 1 -type d -empty -delete
      rm -rf node_modules/.bin node_modules/.package-lock.json
      mv node_modules ${pkgDir}/node_modules
      makeWrapper ${lib.getExe nodejs_24} $out/bin/devin-search-mcp \
        --add-flags ${pkgDir}/dist/cli.mjs \
        --set-default DEVIN_RG_PATH ${lib.getExe ripgrep}
      install -Dm644 ${pkgDir}/LICENSE ${pkgDir}/README.md -t $out/share/doc/devin-search-mcp

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      $out/bin/devin-search-mcp --version | grep -Fx 'devin-search-mcp v${source.version}'

      # StdioServerTransport aborts in-flight requests if stdin closes before tools/list replies
      : >tools.json
      {
        printf '%s\n' \
          '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"check","version":"0"}}}' \
          '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
          '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}'
        for _ in $(seq 1 100); do
          grep -qF '"id":2' tools.json && break
          sleep 0.05
        done
      } | $out/bin/devin-search-mcp mcp >tools.json
      grep -qF '"name":"devin_code_search"' tools.json
      grep -qF '"name":"devin_web_search"' tools.json

      test -f $out/share/doc/devin-search-mcp/LICENSE
      test -f $out/share/doc/devin-search-mcp/README.md

      runHook postInstallCheck
    '';

    meta = {
      description = "Devin semantic codebase search and web search CLI and MCP server";
      homepage = "https://github.com/MZWNET/devin-search-mcp";
      changelog = "https://github.com/MZWNET/devin-search-mcp/releases/tag/v${source.version}";
      license = lib.licenses.mit;
      mainProgram = "devin-search-mcp";
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
