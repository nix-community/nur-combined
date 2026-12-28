{
  buildPythonPackage,
  darnit-amber,
  darnit-core,
  hatchling,
}:

buildPythonPackage (finalAttrs: {
  pname = "darnit-reproducibility";
  inherit (darnit-core) version src;
  pyproject = true;

  sourceRoot = "${finalAttrs.src.name}/packages/darnit-reproducibility";

  build-system = [ hatchling ];

  dependencies = [ darnit-amber ];

  doCheck = false;

  pythonImportsCheck = [ "darnit_reproducibility" ];

  # Updated together with darnit-core
  passthru.updateScript = null;

  meta = {
    description = "Transitional package for darnit-amber";
    inherit (darnit-core.meta)
      homepage
      changelog
      license
      maintainers
      ;
  };
})
