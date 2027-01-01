{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  buildGoModule,
  go-rice,
}:
let
  pname = "maputnik";
  version = "3.1.0-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "maplibre";
    repo = "maputnik";
    rev = "109e7150e721b66309fa6e77103f5225801b4780";
    hash = "sha256-6L4Ap84SVVs6l8SAAjQHmW5PdIEbmikMOqc48gSvrp0=";
  };

  frontend = buildNpmPackage {
    pname = "${pname}-frontend";
    inherit version src;

    npmDepsHash = "sha256-5o16DB9NEeVea5q3gJN9MQvRR6MYD3HGGiX+vpGR82Q=";
    makeCacheWritable = true;

    buildPhase = ''
      runHook preBuild

      npm exec tsc
      npm exec -- vite build --mode=desktop

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      cp -r dist $out

      runHook postInstall
    '';
  };
in
buildGoModule {
  inherit pname version;
  src = "${src}/desktop";

  vendorHash = "sha256-JZVn9fLfEv1C95RK5WndPZj2T9nlycQWohG5ku9ku64=";

  nativeBuildInputs = [ go-rice ];

  postPatch = ''
    echo -e 'package main\nconst Version = "${version}"\n' > version.go
    cp -r ${frontend} editor
  '';

  preBuild = "rice embed-go";

  postInstall = "mv $out/bin/{desktop,maputnik}";

  passthru = {
    inherit frontend;
  };

  meta = {
    description = "An open source visual editor for the 'MapLibre Style Specification'";
    homepage = "https://github.com/maplibre/maputnik";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.sikmir ];
    mainProgram = "maputnik";
  };
}
