{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
  writeShellApplication,
  coreutils,
  git,
  gnused,
  nix,
}:

buildGoModule rec {
  pname = "artex-global";
  version = "0.3.15-global.1";

  src = fetchFromGitHub {
    owner = "jiwoochris";
    repo = "artex-global";
    tag = "v${version}";
    hash = "sha256-5W70NVmyOok1zsTsdhZogGjs2dEZVvNNNX5monlfgts=";
  };

  vendorHash = "sha256-dHoBIcOS3rwhVM+QBBleUtp84nYCtYoZ2EcDTqVAtH0=";

  subPackages = [ "cmd/artex" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
  ];

  env.CGO_ENABLED = "0";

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
    '';
  };

  meta = {
    description = "Global (multilingual) edition of the ARTEX autonomous penetration testing system";
    longDescription = ''
      ARTEX Global is the upstream ARTEX multi-agent penetration testing system
      with the user-facing output localized (English by default; Korean,
      Chinese, Spanish and Japanese selectable). It runs against PostgreSQL.

      This package installs the server without the browser UI embedded: the
      Next.js frontend pulls in next-intl, which needs @swc/core 1.16, whose
      native loader refuses every cache root inside the Nix build sandbox
      (https://github.com/swc-project/swc/issues/12542). Build web/out from the
      same source with `npm ci && npm run build:static` and point STATIC_DIR at
      it to get the UI. The data directory defaults to `data/` next to the
      executable, so pass `-data DIR` with a writable path. The binary is
      installed as `artex-global` so it can coexist with the BaaRai ARTEX
      package. A sample config and the skills directory are in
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
