{
  lib,
  callPackage,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "python-environment-tools";
  version = "2026.14";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "python-environment-tools";
    tag = "release/${finalAttrs.version}";
    hash = "sha256-dIePmoSPE5t7GSYMHFweRXhWK5OUKzoDf+ngjbvPKBc=";
  };

  cargoHash = "sha256-xsHWnGb7hWEZyoDqXcRxbrhinHhAlrCFtH+uVbFmh30=";

  passthru = {
    updateScript = nix-update-script { };
    autoLinkScript = callPackage ./auto-link-script.nix { };
  };

  meta = {
    description = "Performant Python environment tooling and support, such as locating all global Python installs and virtual environments";
    homepage = "https://github.com/microsoft/python-environment-tools";
    changelog = "https://github.com/microsoft/python-environment-tools/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "pet";
  };
})
