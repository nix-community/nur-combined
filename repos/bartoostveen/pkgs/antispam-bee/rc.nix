{
  lib,
  php,
  fetchFromGitHub,
}:

php.buildComposerProject2 (finalAttrs: {
  pname = "antispam-bee";
  version = "3.0.0-rc.2";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "pluginkollektiv";
    repo = "antispam-bee";
    tag = finalAttrs.version;
    hash = "sha256-tJppiK9Vhg9u17ZJdUG8KcUwjGKJzqhJAdcqWLEGarM=";
    leaveDotGit = true; # Because of their .gitattributes file
  };

  vendorHash = "sha256-xHOVSuSO73It/Ex3ea5RtbtOIhkfM5hsZwHo0VPPwKw=";
  composerLock = ./rc.composer.lock;
  composerStrictValidation = false;

  installPhase = ''
    runHook preInstall
    cp -R ./. $out
    runHook postInstall
  '';

  # No update script, does not work with composer.lock/rc version

  meta = {
    description = "Another popular solution to fight spam is Antispam Bee“ – Matt Mullenweg, Q&A WordCamp Europe 2014";
    homepage = "https://github.com/pluginkollektiv/antispam-bee";
    changelog = "https://github.com/pluginkollektiv/antispam-bee/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ bartoostveen ];
    platforms = lib.platforms.all;
  };
})
