{
  lib,
  stdenv,
  fetchFromGitHub,
  gradle_9,
  jdk17_headless,
  makeBinaryWrapper,
  callPackage,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "jadx-headless-mcp";
  version = "0.9.0";

  src = fetchFromGitHub {
    owner = "1013503897";
    repo = "jadx-headless-mcp";
    rev = "v${finalAttrs.version}";
    hash = "sha256-xKcMZis0pwEHzskkkcsL8MsQhyXSCZbDtLVqb6Sz/eU=";
  };

  nativeBuildInputs = [
    gradle_9
    jdk17_headless
    makeBinaryWrapper
  ];

  # Upstream's Gradle wrapper pins 9.9.4, which is what nixpkgs' gradle_9 ships.
  mitmCache = gradle_9.fetchDeps {
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };

  # build.gradle.kts declares `kotlin { jvmToolchain(17) }`, and the offline build
  # (the Gradle setup hook passes --offline) cannot provision one from the network.
  gradleFlags = [
    "-Dorg.gradle.java.installations.paths=${jdk17_headless.home}"
    "-Dorg.gradle.java.installations.auto-download=false"
  ];

  # The `application` plugin's installDist output carries upstream's
  # applicationDefaultJvmArgs (-Xms128M, MaxRAMPercentage, slf4j->stderr).
  # shadowJar is built in the same pass so `passthru.jar` can hand out the
  # portable fat jar that upstream's plugin path downloads at first start.
  gradleBuildTask = "installDist shadowJar";

  doCheck = false;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/jadx-headless-mcp
    cp -r build/install/jadx-headless-mcp/. $out/share/jadx-headless-mcp/

    mkdir -p $out/share/java
    cp build/libs/*-all.jar $out/share/java/

    mkdir -p $out/bin
    makeBinaryWrapper $out/share/jadx-headless-mcp/bin/jadx-headless-mcp \
      $out/bin/jadx-headless-mcp \
      --set JAVA_HOME ${jdk17_headless.home}

    runHook postInstall
  '';

  # The fat jadx-headless-mcp-<version>-all.jar (for `java -jar` MCP client
  # entries) is installed here and re-exported as a child package, mirroring
  # `pctx.passthru.py`:
  #   nix build .#jadx-headless-mcp.jar --print-out-paths
  passthru.jar = callPackage ./jar.nix { jadx-headless-mcp = finalAttrs.finalPackage; };

  meta = with lib; {
    description = "Android static analysis for MCP clients, powered by JADX.";
    homepage = "https://github.com/1013503897/jadx-headless-mcp";
    license = licenses.asl20;
    mainProgram = "jadx-headless-mcp";
    sourceProvenance = with sourceTypes; [
      fromSource
      binaryBytecode # mitm cache
    ];
    platforms = platforms.unix;
  };
})
