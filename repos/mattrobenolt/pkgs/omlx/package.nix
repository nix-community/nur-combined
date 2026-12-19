{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  # The upstream DMG is built per macOS generation. "macos26-27" covers
  # macOS 26 and 27; "sequoia" is the macOS 15 build.
  variant ? "macos26-27",
}:

let
  versionData = builtins.fromJSON (builtins.readFile ./hashes.json);
  inherit (versionData) version hashes;

  assetSuffix =
    {
      "macos26-27" = "macos26-27";
      sequoia = "macos15-sequoia";
    }
    .${variant} or (throw "omlx: unsupported variant ${variant}");

  system = stdenvNoCC.hostPlatform.system;
  # The default DMG is keyed by system; alternate variants carry a suffix.
  hashKey = if variant == "macos26-27" then system else "${system}-${variant}";
in
stdenvNoCC.mkDerivation {
  pname = "omlx";
  inherit version;

  src = fetchurl {
    url = "https://github.com/jundot/omlx/releases/download/v${version}/oMLX-${version}-${assetSuffix}.dmg";
    # Keep evaluation working on systems with no published DMG. Build fails
    # with a hash mismatch there, which is the intended behavior.
    hash = hashes.${hashKey} or lib.fakeHash;
  };

  # The DMG is APFS; nixpkgs undmg only handles HFS, _7zz handles both.
  nativeBuildInputs = [ _7zz ];

  sourceRoot = ".";

  dontPatch = true;
  dontConfigure = true;
  dontBuild = true;
  # Vendored config.sub/config.guess files in the bundled site-packages are
  # not used for building anything.
  dontUpdateAutotoolsGnuConfigScripts = true;
  # The bundle is signed; Homebrew's stripping and relocation passes corrupt
  # signed Mach-O files on macOS 27. Nix fixup (strip) does too.
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/Applications $out/bin
    cp -R oMLX.app $out/Applications/oMLX.app

    # The app-bundle CLI wrapper resolves its own realpath, so the symlink is
    # enough to expose the CLI. omlx-cluster-python answers peer discovery
    # probes when cluster inference is enabled.
    ln -s ../Applications/oMLX.app/Contents/MacOS/omlx-cli $out/bin/omlx
    ln -s ../Applications/oMLX.app/Contents/MacOS/omlx-cluster-python $out/bin/omlx-cluster-python

    runHook postInstall
  '';

  meta = {
    description = "LLM inference server optimized for Apple Silicon";
    homepage = "https://github.com/jundot/omlx";
    license = lib.licenses.asl20;
    platforms = [ "aarch64-darwin" ];
    maintainers = [ ];
    mainProgram = "omlx";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
