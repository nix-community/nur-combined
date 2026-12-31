# https://github.com/NixOS/nixpkgs/pull/567590
{
  buildPythonPackage,
  darwin,
  lib,
  nixpkgsPath,
  pyobjc-core,
  pyobjc-framework-Cocoa,
  setuptools,
  unittestCheckHook,
}:
buildPythonPackage (finalAttrs: {
  pname = "pyobjc-framework-SystemConfiguration";
  pyproject = true;

  inherit (pyobjc-core) version src;

  sourceRoot = "${finalAttrs.src.name}/pyobjc-framework-SystemConfiguration";

  build-system = [setuptools];

  buildInputs = [darwin.libffi];

  nativeBuildInputs = [darwin.DarwinTools];

  nativeCheckInputs = [unittestCheckHook];

  patches = [(nixpkgsPath + "/pkgs/development/python-modules/pyobjc-core/use-PATH-for-macOS-tools.patch")];

  preCheck = ''
    rm PyObjCTest/test_scdynamicstorecopydhcpinfo.py
  '';

  dependencies = [
    pyobjc-core
    pyobjc-framework-Cocoa
  ];

  env.NIX_CFLAGS_COMPILE = toString [
    "-I${lib.getDev darwin.libffi}/include"
    "-Wno-error=unused-command-line-argument"
  ];

  pythonImportsCheck = ["SystemConfiguration"];

  meta = {
    description = "PyObjC wrappers for the SystemConfiguration framework on macOS";
    homepage = "https://github.com/ronaldoussoren/pyobjc";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    platforms = lib.platforms.darwin;
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
})
