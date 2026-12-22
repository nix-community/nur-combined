{
  lib,
  callPackage,
  php,
  fetchFromGitHub,
  nix-update-script,
}:

php.buildComposerProject2 (finalAttrs: {
  pname = "antispam-bee";
  version = "2.12.0";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "pluginkollektiv";
    repo = "antispam-bee";
    tag = finalAttrs.version;
    hash = "sha256-o9ATth3PjlJd0crh50U5pGK7OfMxccXFC3WuoeIeI4k=";
    leaveDotGit = true; # Because of their .gitattributes file
  };

  vendorHash = "sha256-V6/IVC0F5YdwR7YKfp4WpPhwiYueigrBwOmTvTzCJ4w=";
  composerStrictValidation = false;

  installPhase = ''
    runHook preInstall
    cp -R ./. $out
    runHook postInstall
  '';

  passthru = {
    updateScript = nix-update-script { };

    # Because overriding vendorHash doesn't work with buildComposerProject2
    rc =
      lib.trace "antispam-bee.rc: this passthru attribute is likely to be removed in the near future"
        (callPackage ./rc.nix { });
  };

  meta = {
    description = "Another popular solution to fight spam is Antispam Bee“ – Matt Mullenweg, Q&A WordCamp Europe 2014";
    homepage = "https://github.com/pluginkollektiv/antispam-bee";
    changelog = "https://github.com/pluginkollektiv/antispam-bee/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ bartoostveen ];
    platforms = lib.platforms.all;
  };
})
