{
  buildNpmPackage,
  fetchFromGitHub,
  lib,
  nix-update-script,

  libsecret,
  pkg-config,
}:
buildNpmPackage (finalAttrs: {
  pname = "some-sass-language-server";
  version = "2.3.10";
  src = fetchFromGitHub {
    owner = "wkillerud";
    repo = "some-sass";
    rev = "some-sass-language-server@${finalAttrs.version}";
    hash = "sha256-fOFotKFAqmFoIf8Ro1jEj6R6NuBDSCo1g4fUW4joqsU=";
  };

  npmDepsHash = "sha256-24CcnrYRxyVnAANlhkfg5t7EybTK61mY3jnRRMV5B6c=";

  npmBuildScript = "build:production";
  npmRebuildFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ libsecret ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{libexec,bin}
    cp -r packages/language-server $out/libexec/some-sass-language-server
    ln -s $out/libexec/some-sass-language-server/bin/some-sass-language-server $out/bin

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "some-sass-language-server@(.*)"
    ];
  };

  meta = {
    description = "Language server with improved support for SCSS, Sass indented and SassDoc. Workspace awareness and full support for Sass modules";
    homepage = "https://wkillerud.github.io/some-sass/";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    mainProgram = "some-sass-language-server";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
