{
  lib,
  python3Packages,
  fetchFromGitHub,
  nix-update-script,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "dns-exporter";
  version = "1.2.4";

  pyproject = true;

  src = fetchFromGitHub {
    owner = "tykling";
    repo = "dns_exporter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-c8DOHfc9CJWK5KJaDXkATsG+0jEC7Xi2Ou0OtwJPxGs=";
  };

  build-system = [
    python3Packages.setuptools
    python3Packages.setuptools-scm
  ];

  dependencies = [
    python3Packages.aioquic
    python3Packages.cryptography
    python3Packages.dnspython
    python3Packages.h2
    python3Packages.httpcore2
    python3Packages.httpx2
    python3Packages.idna
    python3Packages.prometheus-client
    python3Packages.pysocks
    python3Packages.pyyaml
  ];

  optional-dependencies = {
    test = [
      python3Packages.chardet
      python3Packages.coverage
      python3Packages.gera2ld-pyserve
      python3Packages.gera2ld-socks
      python3Packages.pytest
      python3Packages.pytest-cov
      python3Packages.pytest-mock
      python3Packages.pytest-order
      python3Packages.pytest-randomly
      python3Packages.pytest-rerunfailures
      python3Packages.requests
      python3Packages.tox
      python3Packages.types-pyyaml
    ];
  };

  pythonImportsCheck = [
    "dns_exporter"
  ];

  pythonRelaxDeps = [
    "prometheus-client"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A multi-target Prometheus exporter with an exclusive focus on DNS monitoring";
    homepage = "https://github.com/tykling/dns_exporter";
    changelog = "https://github.com/tykling/dns_exporter/blob/${finalAttrs.src.rev}/CHANGELOG.rst";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "dns_exporter";
  };
})
