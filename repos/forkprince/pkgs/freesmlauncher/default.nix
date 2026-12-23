{
  graalvmPackages,
  javaPackages,
  jdks ? null,
  makeWrapper,
  stdenvNoCC,
  fetchurl,
  jdk17,
  jdk21,
  jdk25,
  _7zz,
  jdk8,
  lib,
}: let
  ver = lib.helper.read ./version.json;

  # Same JVM packs as freesm's flake.
  jvmPack = rec {
    openjdk = [jdk8 jdk17 jdk21 jdk25];
    temurin = with javaPackages.compiler.temurin-bin; [jdk-8 jdk-17 jdk-21 jdk-25];
    corretto = with javaPackages.compiler; [corretto17 corretto21 corretto25];
    graal-ce = with graalvmPackages; [graalvm-ce];
    graal-unfree = with graalvmPackages; [graalvm-oracle_17 graalvm-oracle_25];
    allPack = openjdk ++ temurin ++ corretto ++ graal-ce ++ graal-unfree;
  };

  selectedJdks =
    if jdks == null
    then jvmPack.openjdk
    else jdks;

  javaPaths = lib.makeSearchPath "bin/java" selectedJdks;
  javaBinPath = lib.makeBinPath selectedJdks;

  pname = "freesmlauncher";
  inherit (ver) version;
  src = fetchurl (lib.helper.getPlatform stdenvNoCC.hostPlatform.system ver);

  meta = {
    description = "Prism Launcher fork that removes offline account restrictions and adds custom auth servers";
    homepage = "https://freesmlauncher.org/";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [Prinky];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = pname;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };

  passthru = {
    inherit jvmPack;
    jdks = selectedJdks;
    javaPaths = javaPaths;
  };

  common = {
    inherit pname version src meta;
  };
in
  if stdenvNoCC.hostPlatform.isDarwin
  then
    (stdenvNoCC.mkDerivation (lib.helper.mkDarwin (common
      // {
        nativeBuildInputs = [_7zz makeWrapper];

        postFixup = ''
          app="$out/Applications/Freesm Launcher.app"

          wrapProgram "$app/Contents/MacOS/freesmlauncher" \
            --prefix FREESMLAUNCHER_JAVA_PATHS : "${javaPaths}" \
            --prefix PATH : "${javaBinPath}" \
            --set QT_PLUGIN_PATH "$app/Contents/PlugIns" \
            --set QT_QPA_PLATFORM_PLUGIN_PATH "$app/Contents/PlugIns/platforms"
        '';
      })))
    // {inherit passthru;}
  else
    lib.helper.mkAppImage (common
      // {
        inherit passthru;

        desktopName = "Freesm Launcher";
        desktopComment = "Discover, manage, and play Minecraft instances";
        desktopId = "org.freesmlauncher.FreesmLauncher";
        icon = "org.freesmlauncher.FreesmLauncher";
        startupWMClass = "FreesmLauncher";
        categories = ["Game" "ActionGame" "AdventureGame" "Simulation" "PackageManager"];
        extraDesktopItem = {
          keywords = ["game" "minecraft" "mc"];
          mimeTypes = [
            "application/zip"
            "application/x-modrinth-modpack+zip"
            "x-scheme-handler/curseforge"
            "x-scheme-handler/prismlauncher"
            "x-scheme-handler/freesmlauncher"
          ];
        };

        profile = ''
          export FREESMLAUNCHER_JAVA_PATHS="${javaPaths}"
          export PATH="${javaBinPath}:$PATH"
        '';
      })
