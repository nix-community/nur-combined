{
  lib,
  python314Packages,
  nix-update-script,
}:

let
  pythonPackages = python314Packages;
in
pythonPackages.buildPythonApplication (finalAttrs: {
  pname = "meshcoredecoder";
  version = "0.4.0";
  pyproject = true;

  src = pythonPackages.fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-OElcM2sNkoFMh2yVnT59Y2y3Wkfjw8AGK4t9OuIj/Gs=";
  };

  build-system = with pythonPackages; [
    setuptools
  ];

  dependencies = with pythonPackages; [
    click
    cryptography
    pycryptodome
    wheel
    pynacl
  ];

  optional-dependencies = with pythonPackages; {
    dev = [
      black
      pylint
      pytest
      pytest-cov
    ];
  };

  pythonImportsCheck = [
    "meshcoredecoder"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Complete Python implementation of the MeshCore Packet Decoder";
    homepage = "https://pypi.org/project/meshcoredecoder/";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ bartoostveen ];
    platforms = lib.platforms.all;
    mainProgram = "meshcore-decode";
  };
})
