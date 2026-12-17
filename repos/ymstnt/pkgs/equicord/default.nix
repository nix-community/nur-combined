{
  fetchFromGitHub,
  git,
  lib,
  nodejs,
  pnpm_12,
  fetchPnpmDeps,
  pnpmConfigHook,
  stdenv,
  zstd,
  nix-update-script,
  buildWebExtension ? false,
}:
let
  # Since 1.15.22, upstream pins pnpm@12.28.0 and uses the ":peer" overrides
  # pseudo-selector (added in pnpm 12.17.0) in pnpm-workspace.yaml, which
  # nixpkgs' pnpm_12 (12.9.0) cannot parse:
  # "ERR_PNPM_INVALID_SELECTOR: Cannot parse the \"eslint:peer\" selector".
  # Build the upstream-pinned version with the nixpkgs pnpm 12 recipe instead
  # (same hashes and approach as nixpkgs PR #569968). Once nixpkgs ships
  # pnpm_12 >= 12.17, this override can simply become `pnpm_12` again.
  pnpm =
    (pnpm_12.override {
      version = "12.28.0";
      srcHash = "sha256-EgKdmqkT0LPXb5rN8NGMTZiWjwNFoT88OBIyYFcVaWU=";
      cargoHash = "sha256-kETnyord1O/8WZS09HP40FamYSJGJxBmY7uGIBfHJaU=";
      # 12.28.0 already includes the webpki-root-certs 1.0.10 /
      # rustls-webpki 0.103.16 bump and the CVE-2026-145650 fix.
      patches = [ ];
      cargoPatches = [ ];
    }).overrideAttrs
      (oldAttrs: {
        # pnpm 12.15+ links libzstd through zstd-sys via pkg-config.
        buildInputs = (oldAttrs.buildInputs or [ ]) ++ [ zstd ];
      });
in
stdenv.mkDerivation (finalAttrs: {
  # Upstream switched from date tags (e.g. 2026-10-08) to semver tags (e.g. v1.15.13.0).
  # The old date tags still exist, so the update script only matches the semver ones.
  pname = "equicord";
  version = "1.15.22.4";

  src = fetchFromGitHub {
    owner = "Equicord";
    repo = "Equicord";
    tag = "v${finalAttrs.version}";
    hash = "sha256-nh9LcMGk70sdwWVe7K8nxkt6unNkDvdc3+5b8WDAP5s=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 4;
    hash = "sha256-zpf8whOLeM7pUQ0Ia8CXiw1t0V/TNyx5YZIac/wL18s=";
  };

  nativeBuildInputs = [
    git
    nodejs
    pnpmConfigHook
    pnpm
  ];

  env = {
    EQUICORD_REMOTE = "${finalAttrs.src.owner}/${finalAttrs.src.repo}";
    EQUICORD_HASH = "${finalAttrs.src.tag}";
  };

  buildPhase = ''
    runHook preBuild

    pnpm run ${if buildWebExtension then "buildWeb" else "build"} \
      -- --standalone --disable-updater

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    cp -r dist/${lib.optionalString buildWebExtension "chromium-unpacked/"} $out

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "^v(\\d+\\.\\d+\\.\\d+\\.\\d+)$"
    ];
  };

  meta = {
    description = "Other cutest Discord client mod";
    homepage = "https://github.com/Equicord/Equicord";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
})
