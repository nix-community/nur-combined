{ fetchFromGitHub
, fetchPnpmDeps
, lib
, nix-update-script
, pnpmBuildHook
, pnpmConfigHook
, stdenvNoCC

  # Dependencies
, nodejs
, pnpm_10
}:

# TODO: Does this matter?
#
#     Could not fetch from `https://fonts.google.com/metadata/fonts`.
#     Could not initialize provider `google`. `unifont` will not be able to process fonts provided by this provider.
#     Could not fetch from `https://fonts.google.com/metadata/icons?key=material_symbols&incomplete=true`.
#     Could not initialize provider `googleicons`. `unifont` will not be able to process fonts provided by this provider.
#     Could not fetch from `https://fonts.bunny.net/list`.
#     Could not initialize provider `bunny`. `unifont` will not be able to process fonts provided by this provider.
#     Could not fetch from `https://api.fontshare.com/v2/fonts`.
#     Could not initialize provider `fontshare`. `unifont` will not be able to process fonts provided by this provider.
#     Could not fetch from `https://api.fontsource.org/v1/fonts`.
#     Could not initialize provider `fontsource`. `unifont` will not be able to process fonts provided by this provider.

let
  inherit (lib) licenses;

  pnpm = pnpm_10;
in
stdenvNoCC.mkDerivation (rssr: {
  pname = "rssr";
  version = "0.7.1";
  meta = {
    description = "Modern frontend for Miniflux designed as an offline-first PWA";
    homepage = "https://heroheman.github.io/rssr/";
    license = licenses.mit;
  };

  passthru.updateScript = nix-update-script { };

  src = fetchFromGitHub {
    owner = "heroheman";
    repo = "rssr";
    rev = "refs/tags/v${rssr.version}";
    hash = "sha256-w+zY28YuE6PzvgxMTr0HuNwKO/O1XDWqF0jBCufWPW4=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit pnpm;
    inherit (rssr) pname src version;
    fetcherVersion = 5;
    hash = "sha256-H+8TFXFpsTM934ujfSJLDASNSvR86Bohhgnu0DHCh/Y=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm
    pnpmBuildHook
    pnpmConfigHook
  ];
  pnpmBuildScript = "generate";
  env.NUXT_TELEMETRY_DISABLED = "1"; # nuxt/nuxt#8915

  installPhase = ''
    runHook preInstall

    mv '.output/public' "$out"

    runHook postInstall
  '';
})
