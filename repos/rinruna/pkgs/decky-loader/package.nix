# Built from source.
{
  lib,
  fetchFromGitHub,
  python3,
  nodejs,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  coreutils,
  psmisc,
  nix-update-script,
}:

python3.pkgs.buildPythonPackage (finalAttrs: {
  pname = "decky-loader";
  version = "4.0.0";

  src = fetchFromGitHub {
    owner = "SteamDeckHomebrew";
    repo = "decky-loader";
    rev = "v${finalAttrs.version}";
    hash = "sha256-zsEwAj44ZZSJRuge2xCBYXE5By24YdNJBl2KBSU4UTA=";
  };

  pnpmDeps = fetchPnpmDeps {
    fetcherVersion = 4;
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    sourceRoot = "${finalAttrs.src.name}/frontend";
    hash = "sha256-MhO7iyLW//51vaGjMIJdqWJRn8FRp3g8ofFQYAsradk=";
  };

  pyproject = true;
  pnpmRoot = "frontend";

  nativeBuildInputs = [
    nodejs
    pnpm_11
    pnpmConfigHook
  ];

  # The frontend bundle is written into backend/decky_loader/static.
  preBuild = ''
    cd frontend
    pnpm build
    cd ../backend
  '';

  build-system = with python3.pkgs; [
    poetry-core
    poetry-dynamic-versioning
  ];

  dependencies = with python3.pkgs; [
    aiohttp
    aiohttp-cors
    aiohttp-jinja2
    certifi
    multidict
    packaging
    setproctitle
    watchdog
  ];

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      coreutils
      psmisc
    ])
  ];

  pythonRelaxDeps = [
    "aiohttp-cors"
    "multidict"
    "packaging"
    "watchdog"
  ];

  passthru = {
    python = python3;
    updateScript = nix-update-script {
      extraArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "A plugin loader for Steam";
    homepage = "https://github.com/SteamDeckHomebrew/decky-loader";
    license = lib.licenses.gpl2Only;
    mainProgram = "decky-loader";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
