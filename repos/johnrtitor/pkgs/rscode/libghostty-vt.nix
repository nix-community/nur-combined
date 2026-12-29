{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  sources,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "libghostty-vt";
  version = builtins.substring 0 7 sources.ghostty.rev;

  src = fetchFromGitHub {
    inherit (sources.ghostty)
      owner
      repo
      rev
      hash
      ;
  };

  # Zig package cache in the layout expected by --system / GHOSTTY_ZIG_SYSTEM_DIR:
  # $deps/<hash>/...
  deps = stdenvNoCC.mkDerivation {
    pname = "libghostty-vt-deps";
    version = finalAttrs.version;
    dontUnpack = true;
    dontBuild = true;
    installPhase = ''
      mkdir -p "$out"
      ${lib.concatMapStringsSep "\n" (dep: ''
        mkdir -p "$out/${dep.storeName}"
        tar xzf ${fetchurl { inherit (dep) url hash; }} -C "$out/${dep.storeName}" --strip-components=1
      '') sources.ghosttyZigDeps}
    '';
  };

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    mkdir -p "$out"
    printf '%s\n' "${finalAttrs.version}" > "$out/version"
  '';

  passthru = {
    inherit (finalAttrs) src deps;
    ghosttyRev = sources.ghostty.rev;
  };

  meta = {
    description = "Pinned Ghostty source/deps used by RSCode";
    homepage = "https://github.com/ghostty-org/ghostty";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
})
