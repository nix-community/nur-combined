{ lib
, buildGoModule
, fetchFromGitHub
}:

buildGoModule (finalAttrs: {
  pname = "hugomods-icons";
  version = "endors/simple-icons/v1.1.1-unstable-2026-12-29";

  src = fetchFromGitHub {
    owner = "hugomods";
    repo = "icons";
    rev = "07045fc2f50ddb3e15d76de60559c9254ff9074a";
    hash = "sha256-d7gUXxjdG7wGK1/MtWScZpLcSLJvXGM0snrIXskTVpY=";
  };

  vendorHash = null;


  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/hugomods/icons
    cp -r . $out/share/hugomods/icons

    runHook postInstall
  '';

  ldflags = [ "-s" ];

  meta = {
    description = "Art: Hugo SVG Icons Module that compatible any SVG image vendors, i.e. Bootstrap, Font Awesome, Simple Icons";
    homepage = "https://github.com/hugomods/icons";
    changelog = "https://github.com/hugomods/icons/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "hugomods-icons";
  };
})
