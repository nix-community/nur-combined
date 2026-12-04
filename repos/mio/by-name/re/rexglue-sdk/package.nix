# Shared, fixed-output checkout for rexglue SDK sources. Consumers can override
# the upstream repository pin and source-specific preparation before submodules
# are initialized.
{
  lib,
  stdenvNoCC,
  git,
  cacert,
  python3,
  coreutils,
  findutils,
  owner ? "rexglue",
  repo ? "rexglue-sdk",
  rev ? "880528c898c3b2ba5feb6d8869a5f53112fd1f95",
  version ? "0-unstable-2026-11-28",
  imguiRev ? null,
  patchScript ? null,
  outputHash ? "sha256-9cj4UkZGy2Q9tbLsK8i3zT6gnWzKofxVqYaum1JJtV0=",
}:
stdenvNoCC.mkDerivation {
  pname = "rexglue-sdk";
  inherit version;

  dontUnpack = true;
  dontPatchShebangs = true;
  nativeBuildInputs = [
    git
    python3
    coreutils
    findutils
  ];

  buildPhase = ''
    runHook preBuild
    export HOME=$TMPDIR
    export GIT_SSL_CAINFO=${cacert}/etc/ssl/certs/ca-bundle.crt
    export GIT_TERMINAL_PROMPT=0

    git clone https://github.com/${owner}/${repo}.git sdk
    git -C sdk checkout ${rev}
    ${lib.optionalString (patchScript != null) ''
      python3 ${patchScript} --sdk sdk
    ''}
    ${lib.optionalString (imguiRev != null) ''
      # Replace an unavailable ImGui gitlink before recursively fetching the
      # SDK's submodules.
      git -C sdk update-index --cacheinfo 160000,${imguiRev},thirdparty/imgui
    ''}
    git -C sdk submodule update --init --recursive

    # Keep submodule .git files required by SDK configure checks, while
    # removing nondeterministic Git metadata and checkout timestamps.
    ${findutils}/bin/find sdk -name .git -type d -prune -exec rm -rf {} +
    ${findutils}/bin/find sdk -name '*.pyc' -delete
    ${findutils}/bin/find sdk -name __pycache__ -type d -prune -exec rm -rf {} +
    ${findutils}/bin/find sdk -name FETCH_HEAD -delete
    ${findutils}/bin/find sdk -name ORIG_HEAD -delete
    ${findutils}/bin/find sdk -exec ${coreutils}/bin/touch -h -d @1 {} +

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a sdk/. $out/
    runHook postInstall
  '';

  outputHashMode = "recursive";
  outputHashAlgo = "sha256";
  inherit outputHash;

  meta = {
    description = "Upstream rexglue SDK";
    homepage = "https://github.com/rexglue/rexglue-sdk";
    license = lib.licenses.unfree;
    platforms = lib.platforms.unix;
  };
}
