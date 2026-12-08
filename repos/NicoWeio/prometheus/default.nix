{ lib
, autoPatchelfHook
, fetchFromGitHub
, python
, proposal
, stdenv
}:

let
  ps = python.pkgs;
  fennel = ps.callPackage ./fennel.nix { pythonPackages = ps; };
in
ps.buildPythonPackage rec {
  pname = "prometheus";
  version = "1.0.0-unstable-2026-12-01";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Harvard-Neutrino";
    repo = "prometheus";
    rev = "57b10c72d862bc10336a95827c30b99dbe087ba5";
    hash = "sha256-0tSNuAuGbp3ltJFkn29GL+07Wzht6vcozQ1iPIZTt90=";
  };

  build-system = [ ps.poetry-core ];
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  # The existing PROPOSAL C++ derivation installs its Python module without
  # wheel metadata, so the wheel metadata check cannot recognize it.
  dontCheckRuntimeDeps = true;
  dependencies = with ps; [
    awkward
    fennel
    fsspec
    h5py
    jax
    jaxlib
    matplotlib
    numpy
    optax
    pandas
    pyarrow
    pyyaml
    scipy
    tqdm
    uproot
    proposal
  ];

  # Prometheus locates resources next to the installed package's parent.
  postInstall = ''
    cp -r resources "$out/${python.sitePackages}/resources"
  '';

  pythonImportsCheck = [ "proposal" "prometheus" ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    (
      cd "$out"
      export PYTHONPATH="$out/${python.sitePackages}''${PYTHONPATH:+:$PYTHONPATH}"
      ${python.interpreter} - <<'PYTHON'
    from prometheus.config_types import RESOURCES_DIR
    from prometheus.utils.geo_utils import from_geo

    positions, keys, medium = from_geo(str(RESOURCES_DIR / "geofiles/demo_water.geo"))
    assert len(positions) == len(keys) > 0
    assert medium.lower() == "water"
    PYTHON
    )
    runHook postInstallCheck
  '';

  meta = {
    description = "Neutrino telescope simulation in ice and water";
    homepage = "https://harvard-neutrino.github.io/prometheus/";
    license = lib.licenses.lgpl21Only;
    platforms = lib.platforms.linux;
  };
}
