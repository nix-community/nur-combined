{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  cel-python,
  jinja2,
  mcp_1,
  packaging,
  pydantic,
  pydantic-ai-slim,
  pyyaml,
  ruamel-yaml,
  nix-update-script,
}:

let
  # Older releases call BetaMessageParam, which is a union since anthropic 2, so
  # that every request to Anthropic models raises a TypeError
  pydantic-ai-slim' =
    if lib.versionOlder pydantic-ai-slim.version "2.60" then
      pydantic-ai-slim.overridePythonAttrs (prevAttrs: {
        postPatch = (prevAttrs.postPatch or "") + ''
          substituteInPlace pydantic_ai/models/anthropic.py \
            --replace-fail 'BetaMessageParam(role=' 'dict(role='
        '';
        doCheck = false;
      })
    else
      pydantic-ai-slim;
in

buildPythonPackage (finalAttrs: {
  pname = "darnit-core";
  version = "0.2.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "darnitdevorg";
    repo = "darnit";
    tag = "v${finalAttrs.version}";
    hash = "sha256-zrh/0DLvedefnfdDn7mLyg2mIkctUEJrlmjmHjc1EyA=";
  };

  sourceRoot = "${finalAttrs.src.name}/packages/darnit";

  build-system = [ hatchling ];

  dependencies = [
    cel-python
    jinja2
    mcp_1
    packaging
    pydantic
    pydantic-ai-slim'
    pyyaml
    ruamel-yaml
  ]
  ++ pydantic.optional-dependencies.email
  ++ pydantic-ai-slim'.optional-dependencies.anthropic
  ++ pydantic-ai-slim'.optional-dependencies.openai;

  doCheck = false;

  pythonImportsCheck = [ "darnit" ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Generic compliance audit framework with plugin architecture";
    homepage = "https://github.com/darnitdevorg/darnit";
    changelog = "https://github.com/darnitdevorg/darnit/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.asl20;
    maintainers = [ lib.maintainers.skyesoss ];
    mainProgram = "darnit";
  };
})
