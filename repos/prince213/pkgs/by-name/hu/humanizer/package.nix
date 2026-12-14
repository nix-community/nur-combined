{
  lib,
  fetchFromGitHub,
  stdenvNoCC,

  # nativeBuildInputs
  installAgentSkills,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "humanizer";
  version = "5.0.0";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "blader";
    repo = "humanizer";
    tag = "v${finalAttrs.version}";
    hash = "sha256-68wIor6AOHc5s49HX4872VFlnTpNkgplGIlDMzSQqjg=";
  };

  nativeBuildInputs = [ installAgentSkills ];

  preInstall = ''
    rm -rf .github scripts AGENTS.md CHANGELOG.md LICENSE README.md
  '';

  meta = {
    description = "Agent skill that removes signs of AI-generated writing from text";
    homepage = "https://github.com/blader/humanizer";
    changelog = "https://github.com/blader/humanizer/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
