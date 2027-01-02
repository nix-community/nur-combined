# Vendored copy of nix/l2m4m.nix from getlinda/linda at
# ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (see ../package.nix for why this is vendored).
# Verbatim apart from this header.
{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,
  markdown,
  latex2mathml,
}:

buildPythonPackage rec {
  pname = "l2m4m";
  version = "1.0.4";
  pyproject = true;

  # The same sdist, by hash, that NVDA's uv.lock pins.
  src = fetchPypi {
    inherit pname version;
    hash = "sha256-f8RR7bKBYEweudb6YmqMzodOig02QcylgcILdUT1E5Y=";
  };

  build-system = [ setuptools ];

  dependencies = [
    markdown
    latex2mathml
  ];

  pythonImportsCheck = [ "l2m4m" ];

  meta = {
    description = "Python-Markdown extension that converts LaTeX to MathML";
    homepage = "https://gitlab.com/parcifal/l2m4m";
    license = lib.licenses.gpl3Only;
  };
}
