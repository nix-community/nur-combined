{
  lib,
  stdenv,
  fetchurl,
  nixosTests,
  jre,
  makeWrapper,
  version,
  hash,
  ...
}:

stdenv.mkDerivation {
  pname = "purpur";
  inherit version;

  src = fetchurl {
    url = "https://api.purpurmc.org/v2/purpur/${
      builtins.replaceStrings [ "-" ] [ "/" ] version
    }/download";
    sha256 = hash;
  };

  nativeBuildInputs = [ makeWrapper ];

  preferLocalBuild = true;

  installPhase = ''
    mkdir -p $out/bin $out/lib/minecraft
    cp -v $src $out/lib/minecraft/server.jar

    makeWrapper ${jre}/bin/java $out/bin/minecraft-server \
      --add-flags "-jar $out/lib/minecraft/server.jar nogui"
  '';

  dontUnpack = true;

  passthru = {
    updateScript = ./update.ts;
    tests = { inherit (nixosTests) minecraft-server; };
  };

  allowSubstitutes = false;

  meta = with lib; {
    description = "Drop-in replacement for Minecraft Paper servers";
    longDescription = ''
      Purpur is a drop-in replacement for Minecraft Paper servers designed for configurability, new fun and exciting
      gameplay features, and performance built on top of Airplane.
    '';
    homepage = "https://purpurmc.org/";
    sourceProvenance = with sourceTypes; [ binaryBytecode ];
    license = licenses.mit;
    platforms = lib.lists.intersectLists (jre.meta.platforms or platforms.all) platforms.unix;
    maintainers = [
      (maintainers.toyvo or {
        name = "Collin Diekvoss";
        email = "Collin@Diekvoss.com";
        github = "ToyVo";
        githubId = 5168912;
      }
      )
    ];
    mainProgram = "minecraft-server";
  };
}
