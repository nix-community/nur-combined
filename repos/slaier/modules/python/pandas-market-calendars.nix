{
  buildPythonPackage,
  exchange-calendars,
  fetchPypi,
  lib,
  pandas,
  setuptools,
}:

buildPythonPackage rec {
  pname = "pandas-market-calendars";
  version = "5.7.3";
  pyproject = true;

  src = fetchPypi {
    pname = "pandas_market_calendars";
    inherit version;
    hash = "sha256-8UE8BLcbZF+sxzXWwVGEXWN1mJEDSLGTds2Ti2Wur6M=";
  };

  build-system = [ setuptools ];

  dependencies = [
    exchange-calendars
    pandas
  ];

  pythonImportsCheck = [ "pandas_market_calendars" ];

  meta = {
    description = "Market and exchange trading calendars for pandas";
    homepage = "https://github.com/rsheftel/pandas_market_calendars";
    license = lib.licenses.mit;
  };
}
