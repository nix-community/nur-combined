{
  lib,
  buildGoModule,
  buildNpmPackage,
  fetchFromGitHub,
  nix-update-script,
}:

let
  version = "0.7.1";

  src = fetchFromGitHub {
    owner = "BaaRai";
    repo = "ARTEX";
    tag = "v${version}";
    hash = "sha256-2qi4n8GZ9hiO8NarAEaaCCLCQWsipxl6NsdVflGNekA=";
  };

  # Next.js static export, embedded into the Go binary through `go:embed`
  # (server/webui_embed.go, built with the `embedui` tag).
  web = buildNpmPackage {
    pname = "artex-web";
    inherit version src;
    sourceRoot = "${src.name}/web";
    npmDepsHash = "sha256-AqYmi2pEVcbhAk/ICWdHxCOikHgsxdwhy5XTzFWNR0c=";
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

  vendorHash = "sha256-CZjFa/aYH4xQyJJD5Xy0+reY87z3lUEwS+TzXvm2akQ=";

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

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "LLM multi-agent autonomous penetration testing system";
    longDescription = ''
      ARTEX runs an autonomous penetration test with a planner and worker agents
      over PostgreSQL, serving its Next.js UI from a single Go binary. It needs
      PostgreSQL 16+ (config.json, ARTEX_PG_DSN or the ARTEX_PG_* variables)       and an LLM endpoint. Its data directory defaults to `data/` next to the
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
