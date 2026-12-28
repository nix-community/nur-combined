# Built from source.
{
  lib,
  stdenv,
  fetchFromGitHub,
  nodejs,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  runCommand,
  nix-update-script,
}:

let
  version = "0.1.0-rc.10";

  src = fetchFromGitHub {
    owner = "Zakkaus";
    repo = "doona";
    tag = "v${version}";
    hash = "sha256-eZWwUCjBFUVgKNNFYPEsgIHav6oj6FQyM7xb9X/579s=";
  };

  liteSrc = runCommand "doona-lite-src-${version}" { } ''
    cp -r ${src}/apps/lite $out
  '';

  liteDeps = fetchPnpmDeps {
    pname = "doona-web-lite";
    inherit version;
    src = liteSrc;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-Hv0bhNPsx/UfrBmUtlTe+wUp03/V2v2SYOBDMoPWyOg=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "doona-web";
  inherit version src;

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-uHd1/zbTwy2H62i65DO7JzlVPuQCyg/uH7/C/IJkYMs=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm_11
    pnpmConfigHook
  ];

  # The hook provisions the root workspace; the lite app has its own lockfile
  # and still resolves some modules from the root node_modules.
  env.pnpm_config_verify_deps_before_run = "false";

  preBuild = ''
    liteStore=$(mktemp -d)
    tar --zstd -xf ${liteDeps}/pnpm-store.tar.zst -C "$liteStore"
    chmod -R +w "$liteStore"
    if [ -f "$liteStore/v11/index.db.sql" ]; then
      sqlite3 "$liteStore/v11/index.db" < "$liteStore/v11/index.db.sql"
      rm "$liteStore/v11/index.db.sql"
    fi
    pnpm --dir apps/lite install \
      --offline --ignore-scripts --frozen-lockfile --store-dir "$liteStore"
  '';

  buildPhase = ''
    runHook preBuild
    pnpm build
    pnpm --dir apps/lite build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/doona $out/share/doona-lite
    cp -r dist/. $out/share/doona/
    cp -r apps/lite/dist/. $out/share/doona-lite/
    rm -rf $out/share/doona/fonts $out/share/doona/.vite
    rm -rf $out/share/doona-lite/fonts $out/share/doona-lite/.vite
    runHook postInstall
  '';

  passthru = {
    inherit liteDeps;
    updateScript = nix-update-script {
      extraArgs = [
        "--use-github-releases"
        "--version=unstable"
        "--version-regex"
        "^v(.+)$"
        "--custom-dep"
        "liteDeps"
      ];
    };
  };

  meta = {
    description = "Static web UI for the honk native API";
    homepage = "https://github.com/Zakkaus/doona";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
  };
})
