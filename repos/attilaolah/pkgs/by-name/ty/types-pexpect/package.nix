{
  buildPythonPackage,
  lib,
  setuptools,
  source,
}:
buildPythonPackage {
  pname = "types-pexpect";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  # Stub packages do not include a test suite.
  doCheck = false;

  pythonImportsCheck = ["pexpect-stubs"];

  meta = {
    description = "Typing stubs for pexpect";
    homepage = "https://github.com/python/typeshed";
    changelog = "https://github.com/typeshed-internal/stub_uploader/blob/main/data/changelogs/pexpect.md";
    license = lib.licenses.asl20;
    maintainers = [lib.maintainers.attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
