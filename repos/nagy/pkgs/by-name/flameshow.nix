{
  lib,
  pkgs,
  python3,
  fetchPypi,
}:

let
  # Re-import this repo to reach the packages listed under python3Packages.
  self = import ../.. { inherit pkgs; };
in
python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "flameshow";
  version = "1.1.5";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-K3qQczjQo/inHUa5BEnYYDYzR4RC0FqAbpBXan3llzI=";
  };

  nativeBuildInputs = [
    python3.pkgs.poetry-core
  ];

  propagatedBuildInputs = [
    python3.pkgs.click
    python3.pkgs.typing-extensions
    python3.pkgs.textual
    python3.pkgs.protobuf5
    self.python3Packages.iteround
    self.python3Packages.flamegraph-textual
  ];

  pythonRelaxDeps = [
    "protobuf"
    "iteround"
    "textual"
  ];

  nativeInstallCheckInputs = [ pkgs.versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = pkgs.nix-update-script { };

  pythonImportsCheck = [ "flameshow" ];

  meta = {
    description = "A terminal Flamegraph viewer";
    homepage = "https://github.com/laixintao/flameshow";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "flameshow";
  };
})
