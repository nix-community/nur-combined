{
  lib,
  fetchFromGitLab,
  python3,
  nix-update-script,
  postgresql,
  writableTmpDirAsHomeHook,
}:

python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "buildgrid";
  version = "0.9.9";
  pyproject = true;

  src = fetchFromGitLab {
    owner = "BuildGrid";
    repo = "buildgrid";
    tag = finalAttrs.version;
    hash = "sha256-EWqrvg2RP5DAnH06PfxgrNuXp6JdoSvspAr5yVzrIq8=";
  };

  pythonRelaxDeps = [
    "pycurl" # 7.45.6 vs 7.46.0
    "sqlalchemy" # 2.0.51 vs 2.1
  ];
  pythonRemoveDeps = [
    "lark-parser" # Nixpkgs calls this package 'lark'
  ];

  # Style checks
  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail " --pycodestyle" ""
  '';

  build-system = with python3.pkgs; [
    setuptools
  ];
  dependencies = with python3.pkgs; [
    alembic
    boto3
    botocore
    buildgrid-metering-client
    click
    cryptography
    dnspython
    grpcio
    grpcio-health-checking
    grpcio-reflection
    janus
    jinja2
    jsonschema
    lark
    mmh3
    protobuf
    psycopg
    pycurl
    pydantic
    pyjwt
    pyyaml
    requests
    sentry-sdk
    sqlalchemy
  ];

  nativeCheckInputs =
    with python3.pkgs;
    [
      fakeredis
      flaky
      flask
      flask-cors
      jwcrypto
      moto
      psutil
      pyopenssl
      pytest-cov-stub
      pytest-forked
      pytest-postgresql
      pytest-xdist
      pytestCheckHook
      redis
    ]
    ++ [
      postgresql
      writableTmpDirAsHomeHook
    ];
  # Upstream does not fork, and forked tests all fail with Python 3.14
  dontUsePytestForked = true;
  preCheck = ''
    # Some tests use paths four levels above their temporary directory
    export TMPDIR=$TMPDIR/a/b/c/d
    mkdir -p $TMPDIR

    moto_server -p 5000 > /dev/null 2>&1 &
    motoPid=$!
    timeout 60 bash -c 'until (: < /dev/tcp/localhost/5000) 2> /dev/null; do sleep 1; done'
  '';
  postCheck = ''
    kill $motoPid
  '';
  enabledTestPaths = [ "tests" ];
  disabledTests = [
    # Expects a background thread to have run within a fixed time
    "test_pruner_thread"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Python remote execution service";
    homepage = "https://buildgrid.build";
    mainProgram = "bgd";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
