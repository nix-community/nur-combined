{
  lib,
  fetchFromGitHub,
  python3Packages,
  libslimbook,
}:

python3Packages.buildPythonPackage rec {
  # The Python project is called "slimbook" (setup.py); the metadata check
  # requires pname to match it
  pname = "slimbook";
  version = "1.27.0";
  pyproject = true;
  src = fetchFromGitHub {
    owner = "Slimbook-Team";
    repo = "python-slimbook";
    tag = version;
    hash = "sha256-sKpsIF1SQtKO0HC5uqyOohkJa1FzxN+uKPCCTBl0ORM=";
  };

  postPatch = ''
    # setup.py never bumps its version
    substituteInPlace setup.py \
      --replace-fail "version='1.0'" "version='${version}'"

    substituteInPlace \
      slimbook/info/__init__.py \
      slimbook/config/__init__.py \
      slimbook/kbd/__init__.py \
      slimbook/smbios/__init__.py \
      slimbook/qc71/__init__.py \
        --replace-fail '_libslimbook = ctypes.CDLL("libslimbook.so.1")' '_libslimbook = ctypes.CDLL("${libslimbook}/lib/libslimbook.so.1")'
  '';

  build-system = [
    python3Packages.setuptools
  ];
  nativeBuildInputs = with python3Packages; [
    setuptools
  ];
  propagatedBuildInputs = [
    python3Packages.pygobject3
    libslimbook
  ];
  postInstall = ''
    find $out -name "__pycache__" -type d | xargs rm -rv
  '';

  meta = {
    # broken = true;
    description = "Python bindings for libslimbook";
    homepage = "https://github.com/Slimbook-Team/python-slimbook";
    license = lib.licenses.lgpl3Plus;
    # maintainers = with lib.maintainers; [ lucasfa ];
  };
}
