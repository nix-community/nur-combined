{ pkgs, stdenv }:

with pkgs.python3Packages;
buildPythonPackage rec {
  pname = "ether-ghost";
  version = "0.2.6";
  pyproject = true;

  propagatedBuildInputs = [ build packaging poetry-core ];
  dependencies = [
    pydantic
    fastapi
    requests
    pycryptodome
    sqlalchemy
    uvicorn
    sqlalchemy-utils
    httpx
    socksio
    chardet
    python-multipart
  ];

  src = pkgs.fetchFromGitHub {
    owner = "Marven11";
    repo = "EtherGhost";
    rev = "37a7ae6b7684b31d572dfb2f5d7462e8d0dcb02b";
    sha256 = "sha256-li+PfvgAUY+RgWq6UeDzpT5DOnIeyNxMdJMFmNyHt+s=";
  };
}
