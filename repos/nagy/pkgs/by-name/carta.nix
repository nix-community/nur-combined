{
  lib,
  rustPlatform,
  fetchCrate,
  versionCheckHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "carta";
  version = "0.0.16";

  src = fetchCrate {
    inherit (finalAttrs) pname version;
    hash = "sha256-HAvUi7mM20Ur9s5OnW0wb/X+u+2HKUeTACizAdEsy3M=";
  };

  cargoHash = "sha256-vNOCChUb01mA/AlZo61pA/FNYGQTq6++8cmh9YSINII=";

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Document converter: parse a source format and render it to a target format";
    homepage = "https://github.com/mfkrause/carta";
    changelog = "https://github.com/mfkrause/carta/releases";
    license = with lib.licenses; [
      mit
      asl20
    ];
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "carta";
  };
})
