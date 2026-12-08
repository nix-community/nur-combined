{ fetchFromGitHub
, lib
, python3Packages
, unstableGitUpdater
}:

let
  inherit (lib) licenses;
in
python3Packages.buildPythonApplication (feedbin-tools: {
  pname = "feedbin-tools";
  version = "0.1.0-unstable-2023-10-26";
  meta = {
    description = "Command line toolkit for working with the Feedbin HTTP API";
    homepage = "https://github.com/crossjam/feedbin-tools";
    license = licenses.asl20;
    mainProgram = "feedbin-tools";
  };

  # passthru.updateScript = unstableGitUpdater { }; # TODO: Configure

  src = fetchFromGitHub {
    owner = "crossjam";
    repo = "feedbin-tools";
    rev = "4a0d51442d02fd66400bd7ae37a78bbb40af4ee9";
    hash = "sha256-9rpMUQ3yln1A8UNdRZO490KvDb8j+Y2dqGyW9H5ayUY=";
  };

  format = "pyproject";
  nativeBuildInputs = with python3Packages; [ setuptools ];
  dependencies = with python3Packages; [
    click
    dateparser
    pyrate-limiter
    requests
    requests-cache
    stamina
    tenacity
  ];

  installCheckPhase = ''
    ${placeholder "out"}/bin/${feedbin-tools.meta.mainProgram} --version
  '';
})
