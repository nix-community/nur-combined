# CocoIndex Code: MCP server for indexing and querying codebases using CocoIndex.
# <https://github.com/cocoindex-io/cocoindex-code>
{
  cocoindex,
  fetchFromGitHub,
  lib,
  nix-update-script,
  python3,
  stdenv,
}:

python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "cocoindex-code";
  version = "0.2.45";
  pyVersion = "1.0.0.dev20260625";

  src = fetchFromGitHub {
    owner = "cocoindex-io";
    repo = "cocoindex-code";
    rev = "v${finalAttrs.version}";
    hash = "sha256-DlTlHlYTNy/Hot/6E3JgLYcuWnC/VbAXYyYY6mZlbrk=";
    leaveDotGit = true;
  };

  patches = [
    ./find-ccc-from-path.patch
  ];

  pyproject = true;

  build-system = with python3.pkgs; [
    hatchling
    hatch-vcs
  ];

  dependencies = [
    cocoindex
  ]
  ++ (with python3.pkgs; [
    litellm
    mcp
    sqlite-vec
    pydantic
    numpy
    einops
    typer
    msgspec
    pathspec
    pyyaml
    questionary
    sentence-transformers
  ]);

  pythonImportsCheck = [
    "cocoindex_code"
    "cocoindex_code.cli"
  ];

  pythonRelaxDeps = [
    "cocoindex"
    "einops"
    "mcp"
    "pathspec"
    "pydantic"
    "sqlite-vec"
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=unstable" ];
  };

  meta = {
    description = "MCP server for indexing and querying codebases using CocoIndex";
    homepage = "https://github.com/cocoindex-io/cocoindex-code";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ colinsane ];
    mainProgram = "cocoindex-code";
    platforms = lib.platforms.linux;
    # XXX(2026-12-23): musl is blocked on visidata
    # XXX(2026-12-23): cross is blocked on python3Packages.torch
    broken =
      stdenv.hostPlatform.isMusl
      || (stdenv.hostPlatform.isAarch64 && stdenv.hostPlatform != stdenv.buildPlatform);
  };
})
