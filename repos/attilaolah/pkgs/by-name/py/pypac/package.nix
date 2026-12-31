# https://github.com/NixOS/nixpkgs/pull/567590
{
  buildPythonPackage,
  dukpy,
  lib,
  pyobjc-framework-SystemConfiguration,
  publicsuffixlist,
  pytestCheckHook,
  requests,
  setuptools,
  source,
  stdenv,
  wheel,
}:
buildPythonPackage {
  pname = "pypac";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;
  pyproject = true;

  build-system = [setuptools wheel];

  dependencies =
    [
      dukpy
      publicsuffixlist
      requests
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [pyobjc-framework-SystemConfiguration];

  nativeCheckInputs = [pytestCheckHook];

  disabledTests =
    [
      # Require DNS lookups.
      "test_isResolvable"
      "test_isInNet"
      "test_dnsResolve"
      "test_dnsResolveEx"
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      # Requires a resolvable local hostname.
      "test_myIpAddress"
    ];

  pythonImportsCheck = ["pypac"];

  meta = {
    description = "Proxy auto-config and auto-discovery for Python";
    homepage = "https://github.com/carsonyl/pypac";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
