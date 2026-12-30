{
  fetchFromGitHub,
  lib,
  nix-update-script,
  python3Packages,

  searxng,
}:
python3Packages.buildPythonPackage (finalAttrs: {
  pname = "searxng-bm25-reranker";
  version = "0.4.1";
  src = fetchFromGitHub {
    owner = "Oaklight";
    repo = "searxng-bm25-reranker";
    rev = "bm25-v${finalAttrs.version}";
    hash = "sha256-umq/6jN2iRNOYIzNobyuniu5MwB66PM7Shs1BNjyPac=";
  };
  sourceRoot = "source/packages/bm25_reranker";

  pyproject = true;
  build-system = with python3Packages; [ setuptools ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "bm25-v(.*)"
    ];
  };

  meta = {
    description = "BM25 reranking plugin for SearXNG using zero-dependency sparse search";
    homepage = "https://github.com/Oaklight/searxng-bm25-reranker";
    license = lib.licenses.agpl3Plus;
    inherit (searxng.meta) platforms;
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
