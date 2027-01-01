{
  authlib,
  babel,
  buildPythonPackage,
  croniter,
  email-validator,
  flask,
  flask-babel,
  flask-compress,
  flask-cors,
  flask-executor,
  flasgger,
  flit-core,
  geojson-pydantic,
  geopic-tag-reader,
  gunicorn,
  joserfc,
  lib,
  multipart,
  opendal,
  pillow,
  psycopg,
  psycopg-pool,
  pydantic,
  pydantic-extra-types,
  pygeofilter,
  pytest,
  pytestCheckHook,
  python,
  python-dateutil,
  python-dotenv,
  requests,
  rfeed,
  sentry-sdk,
  source,
  tzdata,
  writableTmpDirAsHomeHook,
  yoyo-migrations,
}:
buildPythonPackage {
  pname = "geovisio";
  inherit (source) version src;
  pyproject = true;

  build-system = [flit-core];

  nativeBuildInputs = [babel];

  preBuild = ''
    pybabel compile -d geovisio/translations
  '';

  dependencies = [
    authlib
    croniter
    email-validator
    flask
    flask-babel
    flask-compress
    flask-cors
    flask-executor
    flasgger
    geojson-pydantic
    geopic-tag-reader
    gunicorn
    joserfc
    multipart
    opendal
    pillow
    psycopg
    psycopg-pool
    pydantic
    pydantic-extra-types
    pygeofilter
    python-dateutil
    python-dotenv
    requests
    rfeed
    sentry-sdk
    tzdata
    yoyo-migrations
  ];

  nativeCheckInputs = [
    pytestCheckHook
    writableTmpDirAsHomeHook
  ];
  checkInputs = [pytest];
  # The upstream integration tests require a PostgreSQL/PostGIS database and
  # additional external services; exercise the self-contained doctests instead.
  pytestFlags = [
    "geovisio/utils/cql2.py"
    "geovisio/utils/reports.py"
    "geovisio/web/params.py"
  ];

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail '"psycopg-binary ~= 3.3"' '"psycopg ~= 3.3"'
  '';

  postInstall = ''
    install -Dm644 images/* -t "$out/${python.sitePackages}/images"
  '';

  # Nixpkgs provides newer releases than the upstream constraints allow.
  pythonRelaxDeps = [
    "flask-babel"
    "flask-compress"
    "python-dateutil"
  ];

  pythonImportsCheck = ["geovisio"];

  passthru.sources.src = source.src;

  meta = {
    description = "Panoramax backend API";
    homepage = "https://gitlab.com/panoramax/server/api";
    license = lib.licenses.mit;
    mainProgram = "panoramax_backend";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
