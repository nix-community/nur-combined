{
  # keep-sorted start
  alsa-lib,
  buildNpmPackage,
  bun,
  dbus,
  fetchFromGitHub,
  lib,
  makeWrapper,
  nodejs_22,
  stdenv,
  # keep-sorted end
}: let
  inherit
    (lib)
    # keep-sorted start
    makeLibraryPath
    optionalString
    optionals
    # keep-sorted end
    ;

  linuxDeps = optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    dbus
  ];
in
  buildNpmPackage rec {
    pname = "rocksky-cli";
    version = "0.8.0";

    src = fetchFromGitHub {
      owner = "tsirysndr";
      repo = "rocksky";
      rev = "94c2b8a153c8c0f00cad90663ec3f75bcc9e5bca";
      hash = "sha256-6e3+09y4Bwxy68ojRa5RKoElSRsHdl6PhPL9gRZwi6s=";
    };

    patches = [
      # keep-sorted start
      ./api.patch
      ./login.patch
      # keep-sorted end
    ];

    sourceRoot = "${src.name}/apps/cli";

    npmDepsHash = "sha256-DsrVGZiSZjTMJUd1SqCrEyd/guVZL68qGXapWzSIcOw=";

    postPatch = ''
      substituteInPlace package.json \
        --replace-fail '--packages external' \
          '--external @atproto/* --external @hono/* --external @ipld/* --external @logtape/* --external @modelcontextprotocol/* --external @paralleldrive/* --external @rocksky/* --external @tanstack/* --external axios --external better-sqlite3 --external chalk --external classic-level --external commander --external consola --external cors --external dayjs --external dotenv --external drizzle-kit --external drizzle-orm --external effect --external env-paths --external envalid --external express --external hono --external ink --external jotai --external kysely --external lodash --external md5 --external mpris-service --external multiformats --external open --external ramda --external react --external rockbox-ffi --external table --external unstorage --external uuid --external zod'
    '';

    nodejs = nodejs_22;

    buildInputs = linuxDeps;
    nativeBuildInputs =
      [bun]
      ++ optionals stdenv.hostPlatform.isLinux [makeWrapper];

    postInstall = optionalString stdenv.hostPlatform.isLinux ''
      wrapProgram $out/bin/rocksky \
        --prefix LD_LIBRARY_PATH : ${makeLibraryPath linuxDeps}
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      export HOME="$TMPDIR"
      $out/bin/rocksky --version
      $out/bin/rocksky whoami 2>&1 | grep -F "not logged in"
    '';

    passthru.updateScript = null;

    meta = with lib; {
      # keep-sorted start
      description = "CLI for the decentralized Rocksky music tracking platform";
      homepage = "https://github.com/tsirysndr/rocksky/tree/main/apps/cli";
      license = licenses.asl20;
      mainProgram = "rocksky";
      platforms = platforms.unix;
      # keep-sorted end
    };
  }
