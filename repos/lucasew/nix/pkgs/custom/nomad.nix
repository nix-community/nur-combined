{
  lib,
  stdenv,
  fetchzip,
  autoPatchelfHook,
  glibc,
}:
let
  lock = builtins.fromJSON (builtins.readFile ../../../modot.lock.json);
  release = builtins.head (
    builtins.filter (dep: dep.kind == "tool" && dep.ref == "github:hashicorp/nomad") lock.dependencies
  );
  version = lib.removePrefix "v" release.currentValue;

  system = stdenv.hostPlatform.system;
  arches = {
    x86_64-linux = "amd64";
    aarch64-linux = "arm64";
  };
  arch = arches.${system} or (throw "nomad: unsupported platform ${system}");
  hashes = {
    "2.1.1" = {
      x86_64-linux = "sha256-CNi2h9+hSwQ71KK7S2KbCcqAYbfTzoGJQu3O2O/ZrH4=";
      aarch64-linux = "sha256-5CL+zrihMHDNR2J9xShPB5Db80jIUbFHTEicF90tBQ8=";
    };
  };
  versionHashes = hashes.${version} or { };
in
stdenv.mkDerivation {
  pname = "nomad";
  inherit version;

  src = fetchzip {
    url = "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_linux_${arch}.zip";
    # Unpinned releases intentionally build with fakeHash: the hash mismatch
    # error prints the new hash, so a version bump takes one build to pick up.
    hash = versionHashes.${system} or lib.fakeHash;
    stripRoot = false;
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ glibc ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 nomad $out/bin/nomad
    runHook postInstall
  '';

  meta = {
    description = "Distributed, highly available, datacenter-aware scheduler";
    homepage = "https://developer.hashicorp.com/nomad";
    license = lib.licenses.bsl11;
    mainProgram = "nomad";
    platforms = builtins.attrNames arches;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
