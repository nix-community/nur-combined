{
  lib,
  buildGoModule,
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
  writeShellApplication,
  coreutils,
  git,
  gnused,
  nix,
}:

let
  version = "0.7.3.1";

  src = fetchFromGitHub {
    owner = "BaaRai";
    repo = "ARTEX";
    tag = "v${version}";
    hash = "sha256-iOLGgE7XrmoFh1o8Il/cL/k99rIfx73j4VjbbbNL7u8=";
  };

  # Next.js static export, embedded into the Go binary through `go:embed`
  # (server/webui_embed.go, built with the `embedui` tag).
  web = buildNpmPackage {
    pname = "artex-web";
    inherit version src;
    sourceRoot = "${src.name}/web";
    npmDepsHash = "sha256-n7gNjsq55JVq5PxWOT36xQSBbLKGLC/37DdgigbxUGM=";
    npmBuildScript = "build:static";
    env.NEXT_TELEMETRY_DISABLED = "1";

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r out/. $out/
      runHook postInstall
    '';
  };
in
buildGoModule {
  pname = "artex";
  inherit version src;

  vendorHash = "sha256-PpArzgUlGVNy5oaBNCXgtifrLkv630zAHIGXwFsrnxM=";

  # The UI is only compiled in with this tag; the rest of the server is unchanged.
  tags = [ "embedui" ];
  subPackages = [ "cmd/artex" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
  ];

  env.CGO_ENABLED = "0";

  preBuild = ''
    rm -rf server/webui/dist
    mkdir -p server/webui/dist
    cp -r ${web}/. server/webui/dist/
    chmod -R u+w server/webui/dist
  '';

  # The test suite wants a live PostgreSQL instance and network access.
  doCheck = false;

  postInstall = ''
    mkdir -p $out/share/artex
    cp -r skills config.example.json start.sh $out/share/artex/
  '';

  # nix-update refreshes the Go pins but knows nothing about the embedded UI's
  # npm dependency hash, so recompute that here instead of leaving it stale.
  passthru.updateScript = writeShellApplication {
    name = "update-artex";
    runtimeInputs = [
      coreutils
      git
      gnused
      nix
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="artex"
      ${lib.escapeShellArgs (nix-update-script { })} "$@"

      repo=$(git rev-parse --show-toplevel)
      pkg="$repo/by-name/ar/artex/package.nix"

      # Refresh vendorHash from goModules directly so npmDepsHash mismatches cannot mask it.
      sed -i -E 's|^  vendorHash = .*|  vendorHash = lib.fakeHash;|' "$pkg"
      cd "$repo"
      go_log=$(nix build --no-link .#artex.goModules 2>&1 || true)
      go_hash=$(printf '%s\n' "$go_log" | sed -nE 's/^ *got: *(sha256-[^ ]+)$/\1/p' | head -n 1)
      if [ -z "$go_hash" ]; then
        echo "artex: could not determine the Go vendor hash; set vendorHash by hand" >&2
        exit 1
      fi
      sed -i -E "s|^  vendorHash = lib.fakeHash;|  vendorHash = \"$go_hash\";|" "$pkg"

      # Both patterns are anchored to the attribute's own indentation so they
      # cannot rewrite these lines inside this script.
      sed -i -E 's|^    npmDepsHash = .*|    npmDepsHash = lib.fakeHash;|' "$pkg"
      build_log=$(nix build --no-link .#artex 2>&1 || true)
      npm_hash=$(printf '%s\n' "$build_log" | sed -nE 's/^ *got: *(sha256-[^ ]+)$/\1/p' | head -n 1)
      if [ -z "$npm_hash" ]; then
        echo "artex: could not determine the npm dependency hash; set npmDepsHash by hand" >&2
        exit 1
      fi
      sed -i -E "s|^    npmDepsHash = lib.fakeHash;|    npmDepsHash = \"$npm_hash\";|" "$pkg"
    '';
  };

  meta = {
    description = "LLM multi-agent autonomous penetration testing system";
    longDescription = ''
      ARTEX runs an autonomous penetration test with a planner and worker agents
      over PostgreSQL, serving its Next.js UI from a single Go binary. It needs
      PostgreSQL 16+ (config.json, ARTEX_PG_DSN or the ARTEX_PG_* variables) and
      an LLM endpoint. Its data directory defaults to `data/` next to the
      executable, so pass `-data DIR` with a writable path. The skills directory,
      a start wrapper and a sample config are in $out/share/artex.

      Only use it against systems you are authorized to test.
    '';
    homepage = "https://github.com/BaaRai/ARTEX";
    changelog = "https://github.com/BaaRai/ARTEX/releases/tag/v${version}";
    license = lib.licenses.agpl3Plus;
    mainProgram = "artex";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
