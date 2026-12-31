# https://github.com/NixOS/nixpkgs/pull/567590
{
  buildPythonPackage,
  cattrs,
  lib,
  lxml,
  markdown,
  pathspec,
  pymdown-extensions,
  pytestCheckHook,
  pyyaml,
  requests,
  setuptools,
  source,
  truststore,
  versionCheckHook,
}:
buildPythonPackage {
  pname = "markdown-to-confluence";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  dependencies = [
    cattrs
    lxml
    markdown
    pathspec
    pymdown-extensions
    pyyaml
    requests
    truststore
  ];

  pythonRelaxDeps = [
    "lxml" # nixpkgs has 6.1.3; upstream requires >=6.2
    "pymdown-extensions" # https://github.com/NixOS/nixpkgs/pull/571450
  ];

  nativeCheckInputs = [pytestCheckHook versionCheckHook];

  # Integration tests require credentials and a live Confluence instance.
  enabledTestPaths = ["tests"];

  disabledTests = [
    # Timing-sensitive benchmark test.
    "test_many_paragraphs_processing_time"
  ];

  pythonImportsCheck = ["md2conf"];

  meta = {
    description = "Publish Markdown files to Confluence wiki";
    homepage = "https://github.com/hunyadi/md2conf";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    mainProgram = "md2conf";
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
