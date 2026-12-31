{
  lib,
  python3Packages,
  fetchurl,
}:

python3Packages.buildPythonApplication rec {
  pname = "muse-cli";
  version = "0.3.41";
  pyproject = true;

  # fetchurl rather than fetchPypi: the sdist file name uses an
  # underscore (muse_cli-0.3.41.tar.gz), which fetchPypi's generated
  # URL gets wrong.
  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/source/m/muse-cli/muse_cli-0.3.41.tar.gz";
    hash = "sha256-fVbkmHodIywD8aMrH+tdcUnzfnTFchnNy6woWORmsag=";
  };

  build-system = with python3Packages; [
    hatchling
  ];

  postPatch = ''
    # The older nixpkgs pins this repo builds against carry hatchling
    # 1.28; upstream's >= 1.33 floor is above the features the build
    # actually uses (wheel force-include, license-files), so relax it.
    substituteInPlace pyproject.toml       --replace-fail "hatchling>=1.33" "hatchling"
  '';

  dependencies = with python3Packages; [
    curl-cffi
    noiseprotocol
    protobuf
  ];

  # Upstream declares curl_cffi >= 0.17 and protobuf >= 7.36.2, but the
  # nixpkgs revisions this repo builds against ship older copies of
  # both (curl-cffi 0.14/0.16, protobuf 6.33 in the older pins).
  # muse-cli only uses long-stable APIs of each: curl_cffi's requests
  # and WebSocket clients, and protobuf's descriptor-pool parsing of
  # its bundled .bin descriptors (it ships no generated pb2 code, so
  # there is no gencode/runtime version lock). Relax the pins and take
  # nixpkgs' packages rather than vendoring newer ones; the import
  # check below exercises both at build time. The optional voice-call
  # extra is not included, matching Alek's RPM packages.
  pythonRelaxDeps = [
    "curl-cffi"
    "protobuf"
  ];

  pythonImportsCheck = [
    "muse_cli"
    "muse_cli.cli"
    "muse_cli.gateway"
  ];

  # Upstream has no offline Python test suite in the sdist (its tests
  # are the Bun/TypeScript TUI tests and live-session tests), so the
  # import check above is the build-time verification.
  doCheck = false;

  meta = with lib; {
    description = "Command-line client for your personal muse.ai AI agent";
    homepage = "https://github.com/nikships/muse-cli";
    license = licenses.mit;
    mainProgram = "muse-cli";
  };
}
