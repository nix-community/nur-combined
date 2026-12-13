{
  lib,
  fetchFromGitHub,
  buildNpmPackage,
  python3Packages,
  nix-update-script,
}:

let
  rev = "efe1adde939ebbf813d9936fada369e2e91b7e81";
  version = "0.1.0.dev+${rev}";

  hash        = "sha256-S6l833Xy19B0mDLAZoG1gYRnS8Fe3/+s3HqHEXJSzQE=";
  npmDepsHash = "sha256-8iqKWnBg32p7r+m6+n7h7rI5UB1Jyl9OZ2ulhxWmPmQ=";

  src = fetchFromGitHub {
    owner = "faraplay";
    repo = "zundamahjong";
    inherit rev hash;
  };

  zundamahjong-client = buildNpmPackage {
    pname = "zundamahjong-client";
    inherit version;

    src = "${src}/client";

    inherit npmDepsHash;
    npmPackFlags = [ "--ignore-scripts" ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -r ../client_build/. $out

      runHook postInstall
    '';
  };
in

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "zundamahjong";
  inherit version;
  pyproject = true;

  outputs = [
    "out"
    "doc"
  ];

  inherit src;

  build-system = with python3Packages; [
    setuptools
    setuptools-scm
    sphinxHook
    sphinx-rtd-theme
  ];

  dependencies = with python3Packages; [
    flask
    flask-socketio
    pydantic
    sqlalchemy
    werkzeug
  ];

  preBuild = ''
    cp -r ${zundamahjong-client} client_build
    chmod -R u+w client_build
  '';

  passthru = {
    client = zundamahjong-client;

    updateScript = nix-update-script {
      extraArgs = [
        "--version"
        "branch"
        "--subpackage"
        "client"
      ];
    };

    venv = python3Packages.python.withPackages (ps: [
      ps.gunicorn
      ps.psycopg
      finalAttrs.finalPackage
    ]);
  };

  meta = {
    description = "Web-based mahjong game";
    homepage = "https://github.com/faraplay/zundamahjong";
    license = lib.licenses.mit;
  };
})
