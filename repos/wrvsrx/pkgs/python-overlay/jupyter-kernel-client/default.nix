{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  jupyter-client,
  jupyter-core,
  jupyter-mimetypes,
  requests,
  traitlets,
  typing-extensions,
  websocket-client,
}:
buildPythonPackage {
  pname = "jupyter-kernel-client";
  version = "0.9.0";
  pyproject = true;

  # Upstream did not create a v0.9.0 git tag; this is the exact 0.9.0 release commit.
  src = fetchFromGitHub {
    owner = "datalayer";
    repo = "jupyter-kernel-client";
    rev = "ffc57eee7db20cc7acf0417d580b7b63d7ddda43";
    hash = "sha256-sLB0Evj1/nWA3hVNWLIh+4gRsipFlYccXzQN7os9q1U=";
  };

  build-system = [ hatchling ];

  dependencies = [
    jupyter-client
    jupyter-core
    jupyter-mimetypes
    requests
    traitlets
    typing-extensions
    websocket-client
  ];

  pythonImportsCheck = [ "jupyter_kernel_client" ];

  meta = {
    description = "Jupyter Kernel Client through HTTP and WebSocket";
    homepage = "https://github.com/datalayer/jupyter-kernel-client";
    license = lib.licenses.bsd3;
  };
}
