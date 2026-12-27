final: prev:
let
  python = prev.python3.override {
    packageOverrides = pythonFinal: pythonPrev: {
      ffn = pythonFinal.callPackage ./ffn.nix { };
      hatch-cython = pythonFinal.callPackage ./hatch-cpython.nix { };
      mini-racer = pythonFinal.callPackage ./mini-racer.nix { };
      bt = pythonFinal.callPackage ./bt.nix { };
      akshare = pythonFinal.callPackage ./akshare.nix { };
      alpaca-py = pythonFinal.callPackage ./alpaca-py.nix { };
      exchange-calendars = pythonFinal.callPackage ./exchange-calendars.nix { };
      pyluach = pythonFinal.callPackage ./pyluach.nix { };
      pandas-market-calendars = pythonFinal.callPackage ./pandas-market-calendars.nix { };
      finnhub-python = pythonFinal.callPackage ./finnhub-python.nix { };
      finrl-trading = pythonFinal.callPackage ./finrl-trading.nix { };
    };
  };
in
{
  python3 = python;
  python3Packages = python.pkgs;
}
