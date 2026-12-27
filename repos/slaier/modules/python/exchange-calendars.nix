{
  buildPythonPackage,
  fetchPypi,
  korean-lunar-calendar,
  lib,
  numpy,
  pandas,
  pyluach,
  python-dateutil,
  setuptools-scm,
  toolz,
  tzdata,
}:

buildPythonPackage rec {
  pname = "exchange-calendars";
  version = "4.13.4";
  pyproject = true;

  src = fetchPypi {
    pname = "exchange_calendars";
    inherit version;
    hash = "sha256-urgzxPnE/IwxUG0ydBwoVb5kE+pjnWpluzMIuEvE/RA=";
  };

  build-system = [ setuptools-scm ];

  dependencies = [
    korean-lunar-calendar
    numpy
    pandas
    pyluach
    python-dateutil
    toolz
    tzdata
  ];

  pythonImportsCheck = [ "exchange_calendars" ];

  meta = {
    description = "Exchange trading calendars";
    homepage = "https://github.com/gerrymanoim/exchange_calendars";
    license = lib.licenses.mit;
  };
}
