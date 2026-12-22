{
  jre,
  lib,
  makeWrapper,
  maintainer,
  stdenvNoCC,
  unzip,
}:

stdenvNoCC.mkDerivation {
  pname = "gdstash";
  version = "1.9.0c";

  # NexusMods requires a sign-in to download, so the archive is committed here.
  src = ./GDStash.zip;

  nativeBuildInputs = [
    makeWrapper
    unzip
  ];

  dontUnpack = true;

  installPhase = ''
    runHook preInstall

    # Unpack straight into the output, since the build directory also holds Nix's env-vars file.
    mkdir -p "$out/share/gdstash"
    unzip -q "$src" -d "$out/share/gdstash"
    test -f "$out/share/gdstash/GDStash.jar"

    makeWrapper ${lib.getExe jre} "$out/bin/gdstash" \
      --chdir "$out/share/gdstash" \
      --add-flags "-jar $out/share/gdstash/GDStash.jar"

    runHook postInstall
  '';

  passthru = {
    nexusFileHash = "sha256-K1yUOjYXzXDL401pyfOdDD3USGsvvtYa0QPZcqRxFDc=";
    nexusFileId = "3942";
  };

  meta = {
    description = "External stash manager for Grim Dawn";
    homepage = "https://www.nexusmods.com/grimdawn/mods/2";
    license = lib.licenses.unfree;
    mainProgram = "gdstash";
    maintainers = [ maintainer ];
    platforms = lib.platforms.unix;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
  };
}
