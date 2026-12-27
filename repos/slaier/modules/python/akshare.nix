{
  beautifulsoup4,
  buildPythonPackage,
  curl-cffi,
  fetchPypi,
  html5lib,
  lib,
  lxml,
  mini-racer,
  openpyxl,
  pandas,
  requests,
  setuptools,
  tqdm,
  urllib3,
  xlrd,
}:

buildPythonPackage rec {
  pname = "akshare";
  version = "1.20.97";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-bFfLKUYzkwH+yDH3exoGewjeQkyY67Kh3oBlKCN9URQ=";
  };

  build-system = [ setuptools ];

  dependencies = [
    beautifulsoup4
    curl-cffi
    html5lib
    lxml
    mini-racer
    openpyxl
    pandas
    requests
    tqdm
    urllib3
    xlrd
  ];

  pythonImportsCheck = [ "akshare" ];

  meta = {
    description = "Financial data interface library for Python";
    homepage = "https://github.com/akfamily/akshare";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
}
