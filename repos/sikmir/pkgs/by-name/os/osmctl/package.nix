{
  lib,
  buildGoModule,
  fetchFromGitHub,
  installShellFiles,
}:

buildGoModule (finalAttrs: {
  pname = "osmctl";
  version = "0.1.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "raspbeguy";
    repo = "osm";
    tag = "v${finalAttrs.version}";
    hash = "sha256-JwjUhpsqbg+rLUAcePkn1AInNUUfcFnqAkJpeSk4njs=";
  };

  vendorHash = "sha256-zSYM/XX8R3tOe96ikz9ObwQz9jbggl06vOEgAiSq0Oo=";

  nativeBuildInputs = [ installShellFiles ];

  ldflags = [ "-s" ];

  postInstall = ''
    installManPage man/*
  '';

  meta = {
    description = "OpenStreetMap CLI and TUI";
    homepage = "https://github.com/raspbeguy/osm";
    license = lib.licenses.fre;
    mainProgram = "osmctl";
    maintainers = [ lib.maintainers.sikmir ];
  };
})
