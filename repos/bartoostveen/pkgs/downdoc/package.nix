{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  nodejs_26,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "downdoc";
  version = "1.1.0";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "opendevise";
    repo = "downdoc";
    tag = "v${finalAttrs.version}-stable";
    hash = "sha256-CEpj7+tpGxNn6uY5BttgbjDkpKI6XoIjJQrsVBTICyk=";
  };

  buildInputs = [
    nodejs_26
  ];

  installPhase = ''
    runHook preInstall

    mkdir $out
    cp package.json $out
    cp -r lib $out/
    cp -r bin $out/

    runHook postInstall
  '';

  passthru = {
    updateScript = nix-update-script { };
    unstable = finalAttrs.finalPackage.overrideAttrs (prev: {
      version = "1.1.0-stable-unstable-2026-10-11";

      src = fetchFromGitHub {
        owner = "opendevise";
        repo = "downdoc";
        rev = "07097ef8980832b2addc2a409253a71ea37a2017";
        hash = "sha256-tc2nkT+dzyIKDJOe2AU+ELixa/kOFombl+TbOo5uUa4=";
      };

      passthru = (prev.passthru or { }) // {
        updateScript = nix-update-script { extraArgs = [ "--version=branch=main" ]; };
      };

      meta = (prev.meta or { }) // {
        changelog = null;
      };
    });
  };

  meta = {
    description = "Rapidly converts AsciiDoc to Markdown";
    homepage = "https://github.com/opendevise/downdoc";
    changelog = "https://github.com/opendevise/downdoc/blob/${finalAttrs.src.rev}/CHANGELOG.adoc";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "downdoc";
    platforms = lib.platforms.all;
  };
})
