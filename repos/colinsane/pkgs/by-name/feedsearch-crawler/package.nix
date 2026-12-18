{
  lib,
  fetchFromGitHub,
  python3,
  stdenvNoCC,
  unstableGitUpdater,
}:
stdenvNoCC.mkDerivation {
  pname = "feedsearch-crawler";
  version = "0-unstable-2026-11-19";

  src = fetchFromGitHub {
    owner = "DBeath";
    repo = "feedsearch-crawler";
    rev = "072ada775fb45265bd0a85a63b4a91316d9cfb39";
    hash = "sha256-PJencoj/7xRTOjEpFJO0U2KGfRqCpZyGCG9/LmtyGK4=";
  };

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail 'uv_build >= 0.7.19, <0.9.0' 'uv_build'
  '';

  nativeBuildInputs = [
    python3.pythonOnBuildForHost.pkgs.uv-build
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
  ];

  propagatedBuildInputs = [
    # python3.pkgs.aiodns
    python3.pkgs.aiohttp
    python3.pkgs.beautifulsoup4
    python3.pkgs.brotlipy
    # python3.pkgs.faust-cchardet
    python3.pkgs.feedparser
    python3.pkgs.lxml # optional
    python3.pkgs.python-dateutil
    # python3.pkgs.standard-cgi # alternately: `legacy-cgi`
    python3.pkgs.uvloop
    python3.pkgs.w3lib
    python3.pkgs.yarl
  ];

  nativeCheckInputs = [
    python3.pkgs.pythonImportsCheckHook
  ];

  pythonImportsCheck = [
    "feedsearch_crawler"
  ];

  doCheck = true;
  strictDeps = true;

  passthru.updateScript = unstableGitUpdater {
    hardcodeZeroVersion = true;
  };

  meta = {
    homepage = "https://feedsearch.dev";
    description = "Crawl sites for RSS, Atom, and JSON feeds";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
