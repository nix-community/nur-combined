{
  lib,
  pkgs,
  python3,
  fetchPypi,
}:

python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "images-upload-cli";
  version = "3.0.6";
  pyproject = true;

  src = fetchPypi {
    pname = "images_upload_cli";
    inherit (finalAttrs) version;
    hash = "sha256-vydsMVVBFrr0kEnNx6ZazdhNvHgdMn1xQcVz9DoHems=";
  };

  build-system = [
    python3.pkgs.hatchling
    python3.pkgs.uv-dynamic-versioning
  ];

  dependencies = [
    python3.pkgs.click
    python3.pkgs.httpx
    python3.pkgs.loguru
    python3.pkgs.pillow
    python3.pkgs.pyperclip
    python3.pkgs.python-dotenv
    python3.pkgs.rich
  ];

  pythonImportsCheck = [ "images_upload_cli" ];

  nativeInstallCheckInputs = [ pkgs.versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Upload images via APIs";
    homepage = "https://github.com/DeadNews/images-upload-cli";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "images-upload-cli";
  };
})
