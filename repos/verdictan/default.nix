{ pkgs }:
{
  verdictan-client = pkgs.python3Packages.buildPythonPackage {
    pname = "verdictan-client";
    version = "0.1.0";
    pyproject = true;

    src = pkgs.fetchurl {
      url = "https://files.pythonhosted.org/packages/source/v/verdictan-client/verdictan_client-0.1.0.tar.gz";
      hash = "sha256-IDODWfje5txV6JydSTaBqX5HLLP8aV84y+J878UGQv4=";
    };

    build-system = [ pkgs.python3Packages.setuptools ];
    pythonImportsCheck = [ "verdictan" ];

    meta = {
      description = "Python client for the Verdictan gateway and API";
      homepage = "https://verdictan.com/docs/api/";
      license = pkgs.lib.licenses.mit;
      sourceProvenance = [ pkgs.lib.sourceTypes.fromSource ];
    };
  };
}
