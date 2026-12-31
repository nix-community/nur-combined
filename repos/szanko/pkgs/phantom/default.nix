{ lib
, go
, buildGoModule
, buildGo126Module ? null
, fetchFromGitea
, esbuild
}:

let
  # go.mod requires this Go version or newer.
  minGo = "1.26";

  # Prefer the default Go; fall back to Go 1.26 on older nixpkgs releases.
  buildGo =
    if lib.versionAtLeast go.version minGo then buildGoModule
    else if buildGo126Module != null then buildGo126Module
    else null;
in
(if buildGo != null then buildGo else buildGoModule) (finalAttrs: {
  pname = "phantom";
  version = "0-unstable-2026-11-03";

  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "phantom-org";
    repo = "phantom";
    rev = "b15e803dc7f7075c21dce59248d3993911dbe2ab";
    hash = "sha256-PcQqiJXt3S6StQzT/d/v8gaV83n/VZNeyoqbiaqYonY=";
  };

  vendorHash = "sha256-rXuRrYX2B8CQBI1zcYyjT268iSWKRRnurlsbF7VSSYs=";

  #ldflags = [ "-s" ];
  ldflags = [
    "-s" "-w"
    "-X codeberg.org/kuu7o/phantom/internal/data.Version=${builtins.substring 0 7 finalAttrs.src.rev}"
  ];

  subPackages = [ "cmd/phantom" ];


  # The generated *_templ.go files are committed upstream and match the templ
  # runtime pinned in go.mod; regenerating them with nixpkgs' templ breaks the
  # build whenever the two versions differ, so `templ generate` is not run.
  nativeBuildInputs = [ esbuild ];

  preBuild = ''
    mkdir -p ./web/static
    esbuild ./web/style/style.css --minify --outfile=./web/static/style.css
    esbuild ./web/style/main.css  --minify --outfile=./web/static/main.css
  '';


  meta = {
    description = "An alternative frontend for fandom.com";
    homepage = "https://codeberg.org/phantom-org/phantom";
    license = lib.licenses.gpl3Only;
    maintainers =  with lib.maintainers; [
      szanko
    ];
    mainProgram = "phantom";
    # No Go >= minGo in this nixpkgs: ci.nix skips broken packages.
    broken = buildGo == null;
  };
})
