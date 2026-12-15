{
  pkgs,
  lib,
  fetchFromGitHub,
  vmMemorySize ? 4096,
  vmDiskSize ? 20480,
}:
let
  src = fetchFromGitHub {
    owner = "failsafe-security";
    repo = "artex";
    rev = "b9e51d32922fd9768312a99d015b42bdc5697dd7";
    hash = "sha256-HLkzDqYuimCIB+zrnskwmOx6OltIM2v1rBmkPdBLq6c=";
  };
  containerfileNix = fetchFromGitHub {
    owner = "imincik";
    repo = "containerfile-nix";
    rev = "fdef9976c994685c3af3aa33e7a33a79a567ca59";
    hash = "sha256-F/amthB8HlA3ZHBlieb1n1HITkAY975/ZfUdYskSZLY=";
  };
  buildContainerFile = import "${containerfileNix}/build-containerfile.nix";
  imageName = "artex";
  imageTag = "v0.3.15-safe";
  # containerfile-nix writes a v1 registries.conf, which current Podman
  # rejects. CONTAINERS_REGISTRIES_CONF makes Podman read this file instead.
  # Dockerfile.safe pulls Docker Hub images by short name and digest.
  registriesConf = pkgs.writeText "registries.conf" ''
    unqualified-search-registries = ["docker.io"]
  '';
  # containerfile-nix mounts /tmp as a small tmpfs. Podman's image export
  # scratch space belongs on the VM's storage disk for this large image.
  podman = pkgs.writeShellScriptBin "podman" ''
    export CONTAINERS_REGISTRIES_CONF=${registriesConf}
    export TMPDIR=/var/lib/containerfile-tmp
    ${pkgs.coreutils}/bin/mkdir -p "$TMPDIR"
    ${pkgs.kmod}/bin/modprobe overlay
    exec ${pkgs.podman}/bin/podman --storage-driver=overlay "$@"
  '';
  # Avoid retaining every intermediate container layer in the build VM.
  extraArgs = [
    "--format=docker"
    "--layers=false"
  ];
  # The image is a fixed output: its store path depends only on this name
  # and outputHash, so nixpkgs updates to QEMU, Podman, etc. do not rebuild
  # it. The key changes with the image inputs, so a stale outputHash cannot
  # silently reuse an image built from an older source.
  imageKey = builtins.substring 0 12 (
    builtins.hashString "sha256" (
      builtins.toJSON [
        src.outputHash
        containerfileNix.outputHash
        imageTag
        extraArgs
      ]
    )
  );
in
(lib.overrideDerivation
  (buildContainerFile {
    inherit vmMemorySize vmDiskSize extraArgs;
    pkgs = pkgs // {
      inherit podman;
    };
    name = imageName;
    tag = imageTag;
    script = builtins.readFile "${src}/Dockerfile.safe";
    buildContext = src;
  })
  (_: {
    name = "${imageName}-${imageTag}-${imageKey}";
    # The helper sets __noChroot for network access. A fixed-output
    # derivation gets network access inside the normal sandbox, so the build
    # works with `sandbox = true`; /dev/kvm is available to the VM there.
    __noChroot = false;
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    # The Dockerfile build is not bit-for-bit reproducible. After changing
    # the source or build flags, rebuild and pin the hash Nix reports.
    outputHash = "sha256-sulduTMW9BfFEetNkRrWpZCrSbSwzKrApUptsqdRRZU=";
  })
)
// {
  inherit src imageName imageTag;
  meta = {
    description = "ARTEX image built with upstream Dockerfile.safe via containerfile-nix";
    homepage = "https://github.com/failsafe-security/artex";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
  };
}
