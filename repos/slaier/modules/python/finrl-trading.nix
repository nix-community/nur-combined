{
  alpaca-py,
  bt,
  buildPythonPackage,
  fetchFromGitHub,
  finnhub-python,
  lib,
  lightgbm,
  lxml,
  matplotlib,
  numpy,
  openai,
  pandas,
  pandas-market-calendars,
  plotly,
  pydantic,
  pydantic-settings,
  python-dotenv,
  scikit-learn,
  scipy,
  seaborn,
  setuptools,
  sqlalchemy,
  streamlit,
  typing-extensions,
  tzlocal,
  wheel,
  xgboost,
  yfinance,
}:

buildPythonPackage rec {
  pname = "finrl-trading";
  version = "2.0.2-unstable-2026-09-18";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "AI4Finance-Foundation";
    repo = "FinRL-Trading";
    rev = "4409abe925c904e570be78ebfb5e77ac3491dff8";
    hash = "sha256-JyD4nq0KbYNmgIbRxyf6O0+hBaonHZrg0lM7k0SbShY=";
  };

  build-system = [
    setuptools
    wheel
  ];

  dependencies = [
    alpaca-py
    bt
    finnhub-python
    lightgbm
    lxml
    matplotlib
    numpy
    openai
    pandas
    pandas-market-calendars
    plotly
    pydantic
    pydantic-settings
    python-dotenv
    scikit-learn
    scipy
    seaborn
    sqlalchemy
    streamlit
    typing-extensions
    tzlocal
    xgboost
    yfinance
  ];

  postPatch = ''
    mv src finrl_trading
    sed -i \
      -e '/^pathlib>=/d' \
      -e '/^pytest/d' \
      -e '/^black>=/d' \
      -e '/^flake8>=/d' \
      -e '/^mypy>=/d' \
      -e '/^sphinx>=/d' \
      -e 's/^finnhub>=/finnhub-python>=/' \
      requirements.txt
    find finrl_trading -type f -name '*.py' -exec sed -i \
      -e 's/from src\./from finrl_trading./g' \
      -e 's/import src\./import finrl_trading./g' \
      -e 's/from config\./from finrl_trading.config./g' \
      -e 's/from data\./from finrl_trading.data./g' \
      -e 's/from strategies\./from finrl_trading.strategies./g' \
      -e 's/from trading\./from finrl_trading.trading./g' \
      -e 's/from utils\./from finrl_trading.utils./g' \
      -e 's/from web\./from finrl_trading.web./g' \
      -e 's/from backtest\./from finrl_trading.backtest./g' \
      -e '/^sys\.path\.insert/d' \
      {} +

    sed -i \
      -e '/finrl-dashboard=/d' \
      -e '/finrl-backtest=/d' \
      -e '/finrl-trade=/d' \
      setup.py

    cat > finrl_trading/utils/logging_utils.py <<EOF
    import logging

    def setup_logging(level=logging.INFO):
        logging.basicConfig(level=level)
    EOF

    substituteInPlace setup.py \
      --replace 'find_packages(where="src")' 'find_packages(where=".")' \
      --replace 'package_dir={"": "src"}' 'package_dir={"": "."}' \
      --replace 'src.main:' 'finrl_trading.main:'

    cat > pyproject.toml <<EOF
    [build-system]
    requires = ["setuptools", "wheel"]
    build-backend = "setuptools.build_meta"
    EOF
  '';

  pythonImportsCheck = [ "finrl_trading" ];

  meta = {
    description = "Quantitative trading platform with ML strategies and live trading";
    homepage = "https://github.com/AI4Finance-Foundation/FinRL-Trading";
    license = lib.licenses.asl20;
  };
}
