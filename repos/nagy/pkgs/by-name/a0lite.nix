{
  lib,
  python3,
  fetchFromGitHub,
  nix-update-script,
  versionCheckHook,
}:

python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "a0lite";
  version = "0.17.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "agent0ai";
    repo = "a0lite";
    tag = "v${finalAttrs.version}";
    hash = "sha256-WBs0YiQGw5TDfW8cuCsCaAug8J+mHDonoN2mgo+FqJQ=";
  };

  build-system = [
    python3.pkgs.hatchling
  ];

  postPatch = ''
    substituteInPlace a0lite/extensions/commands.py \
      --replace-fail 'os.execve(sys.executable, [sys.executable, sys.argv[0], *argv], config.started)' \
        'os.execve(sys.executable, [sys.executable, str(paths.ROOT / "__main__.py"), *argv], config.started)'
  '';

  pythonImportsCheck = [
    "a0lite"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "/info";
  versionCheckKeepEnvironment = [ "HOME" ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Agent Zero Lite - a simple, extensible, reliable agent";
    homepage = "https://github.com/agent0ai/a0lite";
    changelog = "https://github.com/agent0ai/a0lite/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "a0lite";
  };
})
