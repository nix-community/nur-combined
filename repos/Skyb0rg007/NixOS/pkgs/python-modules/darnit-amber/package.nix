{
  buildPythonPackage,
  cryptography,
  darnit-core,
  hatchling,
  packaging,
  rfc3161-client,
  sigstore,
}:

buildPythonPackage (finalAttrs: {
  pname = "darnit-amber";
  inherit (darnit-core) version src;
  pyproject = true;

  sourceRoot = "${finalAttrs.src.name}/packages/darnit-amber";

  build-system = [ hatchling ];

  dependencies = [
    cryptography
    darnit-core
    packaging
    rfc3161-client
    sigstore
  ];

  doCheck = false;

  pythonImportsCheck = [ "darnit_amber" ];

  # Updated together with darnit-core
  passthru.updateScript = null;

  meta = {
    description = "Scientific reproducibility checks plugin for darnit";
    inherit (darnit-core.meta)
      homepage
      changelog
      license
      maintainers
      ;
  };
})
