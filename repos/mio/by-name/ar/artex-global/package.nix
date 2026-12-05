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
  version = "0.3.15-global.1";

  src = fetchFromGitHub {
    owner = "jiwoochris";
    repo = "artex-global";
    tag = "v${version}";
    hash = "sha256-5W70NVmyOok1zsTsdhZogGjs2dEZVvNNNX5monlfgts=";
  };

  # Next.js static export, embedded into the Go binary through `go:embed`
  # (server/webui_embed.go, built with the `embedui` tag).
  web = buildNpmPackage {
    pname = "artex-global-web";
    inherit version src;
    sourceRoot = "${src.name}/web";
    npmDepsHash = "sha256-ZvzmX3kLe8BOLQ64xbpK4IfCrlFGwtHygzfmptFSOME=";
    npmBuildScript = "build:static";
    env.NEXT_TELEMETRY_DISABLED = "1";

    # next-intl depends on @swc/core ~1.16.0, and 1.16.13's native loader
    # rejects every cache root inside a user namespace, which is how Nix builds
    # run (swc-project/swc#12542). 1.16.22 has the fix, so the patch bumps the
    # lockfile to it.
    patches = [ ./pin-swc-core.patch ];

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r out/. $out/
      runHook postInstall
    '';
  };
in
buildGoModule {
  pname = "artex-global";
  inherit version src;

  vendorHash = "sha256-dHoBIcOS3rwhVM+QBBleUtp84nYCtYoZ2EcDTqVAtH0=";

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
    # Both ARTEX editions ship a binary called `artex`; keep this one distinct so
    # the two packages can sit in one profile.
    mv $out/bin/artex $out/bin/artex-global

    # Upstream's start.sh execs ./artex, which does not match the renamed
    # binary, so only the runtime data is shipped.
    mkdir -p $out/share/artex
    cp -r skills config.example.json $out/share/artex/
  '';

  # Upstream tags several localized editions (`-global.N`, `-ko.N`, ...) from the
  # same tree, and nix-update's own tag picking is happy to jump to the other
  # ones, so resolve the newest `-global.*` tag here and pin it explicitly.
  passthru.updateScript = writeShellApplication {
    name = "update-artex-global";
    runtimeInputs = [
      coreutils
      git
      gnused
      nix
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="artex-global"

      if ! tags=$(git ls-remote --tags --refs https://github.com/jiwoochris/artex-global.git 'v*-global.*' 2>/dev/null); then
        echo "artex-global: upstream GitHub repository is unavailable; keeping the existing pin v${version}" >&2
        exit 0
      fi
      version=$(printf '%s\n' "$tags" \
        | sed -nE 's#.*refs/tags/v(.*)$#\1#p' \
        | sort -V \
        | tail -n 1)
      if [ -z "$version" ]; then
        echo "artex-global: no -global tag found upstream; keeping the existing pin v${version}" >&2
        exit 0
      fi

      ${lib.escapeShellArgs (nix-update-script { })} --version "$version" "$@"

      # nix-update refreshes the Go pins but knows nothing about the embedded
      # UI's npm dependency hash, so recompute that here instead of leaving it
      # stale (and report a pin-swc-core.patch that no longer applies).
      repo=$(git rev-parse --show-toplevel)
      pkg="$repo/by-name/ar/artex-global/package.nix"

      # Both patterns are anchored to the attribute's own indentation so they
      # cannot rewrite these lines inside this script.
      sed -i -E 's|^    npmDepsHash = .*|    npmDepsHash = lib.fakeHash;|' "$pkg"
      cd "$repo"
      build_log=$(nix build .#artex-global 2>&1 || true)
      npm_hash=$(printf '%s\n' "$build_log" | sed -nE 's/^ *got: *(sha256-[^ ]+)$/\1/p' | head -n 1)
      if [ -z "$npm_hash" ]; then
        echo "artex-global: could not determine the npm dependency hash (does pin-swc-core.patch still apply?); set npmDepsHash by hand" >&2
        exit 1
      fi
      sed -i -E "s|^    npmDepsHash = lib.fakeHash;|    npmDepsHash = \"$npm_hash\";|" "$pkg"
    '';
  };

  meta = {
    description = "Global (multilingual) edition of the ARTEX autonomous penetration testing system";
    longDescription = ''
      ARTEX Global is the upstream ARTEX multi-agent penetration testing system
      with the user-facing output localized (English by default; Korean,
      Chinese, Spanish and Japanese selectable), served from a single Go binary
      with the Next.js UI embedded. It needs PostgreSQL 16+ and an LLM endpoint.
      The binary is installed as `artex-global` so it can coexist with the
      BaaRai ARTEX package. A sample config and the skills directory are in
      $out/share/artex.

      Only use it against systems you are authorized to test.
    '';
    homepage = "https://github.com/jiwoochris/artex-global";
    changelog = "https://github.com/jiwoochris/artex-global/blob/main/CHANGELOG.en.md";
    license = lib.licenses.agpl3Plus;
    mainProgram = "artex-global";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
