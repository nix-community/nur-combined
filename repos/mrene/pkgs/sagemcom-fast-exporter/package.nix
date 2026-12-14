{
  lib,
  buildGo127Module,
  fetchFromGitHub,
  nix-update-script,
}:

buildGo127Module (finalAttrs: {
  pname = "sagemcom-fast-exporter";
  version = "0.7.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "hairyhenderson";
    repo = "sagemcom_fast_exporter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-5x1Mva9HtgJMVooxtW2VvgVvBq1OxHeWNQMgdQfLA3U=";
  };

  vendorHash = "sha256-b3PEaSjh4x4b3+9xddxafkSyVbXvV6aLIsxmRNyYM9E=";

  ldflags = [
    "-s"
    "-w"
    "-X github.com/prometheus/common/version.Version=${finalAttrs.version}"
    "-X github.com/prometheus/common/version.Revision=${finalAttrs.src.tag}"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Prometheus exporter for Sagemcom F@st fibre hubs";
    homepage = "https://github.com/hairyhenderson/sagemcom_fast_exporter";
    changelog = "https://github.com/hairyhenderson/sagemcom_fast_exporter/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ mrene ];
    mainProgram = "sagemcom_fast_exporter";
  };
})
