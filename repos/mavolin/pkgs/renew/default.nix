{
  # NATIVE BUILD INPUTS
  # keep-sorted start
  copyDesktopItems,
  fetchzip,
  ghostscript,
  gradle,
  imagemagick,
  lib,
  makeDesktopItem,
  makeWrapper,
  ripgrep,
  stdenv,
  # keep-sorted end

  # BUILD INPUTS
  # keep-sorted start
  jetbrains, # jetbrains.jdk fixes UI issues under wayland
  # keep-sorted end
}:
let
  jdk = jetbrains.jdk;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "renew";
  version = "5.0";
  src = fetchzip {
    url = "https://www.informatik.uni-hamburg.de/TGI/renew/${finalAttrs.version}/renew${finalAttrs.version}source.zip";
    hash = "sha256-OzsYoGFfTVqoPOJRo6hIqv5n7SNVXXnYE2o/CO+povo=";
  };

  nativeBuildInputs = [
    # keep-sorted start
    copyDesktopItems
    ghostscript
    gradle
    imagemagick
    makeWrapper
    ripgrep
    # keep-sorted end
  ];

  buildInputs = [ jdk ];

  patches = [
    ./build.gradle.patch
  ];
  postPatch = ''
    sed -E "s/'org.xerial:sqlite-jdbc-(([0-9]+\\.){3}[0-9]+)'/'org.xerial:sqlite-jdbc:\\1'/" --in-place src/build.gradle

    junitUnitTestVersion=$(rg 'testImplementation\("org.junit.jupiter:junit-jupiter:(([0-9]+\.){2}[0-9]+)"\)' src/build.gradle -or '$1')
    sed -E \
        's/testRuntimeOnly\("org.junit.platform:junit-platform-launcher"\)/testRuntimeOnly platform("org.junit:junit-bom:'$junitUnitTestVersion'")\n&/' \
        --in-place src/build.gradle

    junitIntegrationTestVersion=$(rg 'integTestImplementation\("org.junit.jupiter:junit-jupiter:(([0-9]+\.){2}[0-9]+)"\)' src/build.gradle -or '$1')
    sed -E 's/integTestRuntimeOnly\("org.junit.platform:junit-platform-launcher"\)/integTestRuntimeOnly platform("org.junit:junit-bom:'$junitIntegrationTestVersion'")\n&/' \
        --in-place src/build.gradle
  '';

  preGradleUpdate = ''
    cd src/
  '';

  gradleBuildTask = "renew";
  mitmCache = gradle.fetchDeps {
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };

  buildPhase = ''
    cd src/
    runHook gradleBuildPhase

    cd ../
    # renewlogo.eps lacks the EPSF marker, so ghostscript would not treat it
    # as an EPS file and ignore -dEPSFitPage
    sed -i '1s/.*/%!PS-Adobe-3.0 EPSF-3.0/' doc/images/renewlogo.eps
    for size in 32 128 256 512; do
      downScaleFactor=4
      upscaleSize=$(($size * 4))
      gs -dSAFER -dBATCH -dNOPAUSE \
          -sDEVICE=pngalpha -dEPSFitPage -dFIXEDMEDIA \
          -g"''${upscaleSize}x''${upscaleSize}" -dDownScaleFactor="$downScaleFactor" \
          -sOutputFile=- -q doc/images/renewlogo.eps \
      | magick png:- -background white -alpha remove -alpha off "icon.$size.png"
    done
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin"
    cp -r src/dist "$out/dist"

    makeWrapper ${lib.getExe jetbrains.jdk} $out/bin/${finalAttrs.meta.mainProgram} \
      --add-flags "-p \"$out/dist:$out/dist/libs\" -m de.renew.loader gui"

    for size in 32 128 256 512; do
      d="$out/share/icons/hicolor/''${size}x''${size}/apps"
      mkdir -p "$d"
      cp "icon.$size.png" "$d/${finalAttrs.meta.mainProgram}.png"
    done

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = finalAttrs.meta.mainProgram;
      desktopName = "Renew";
      comment = finalAttrs.meta.description;
      exec = "${finalAttrs.meta.mainProgram} %F";
      icon = finalAttrs.meta.mainProgram;
      categories = [
        "Development"
        "Education"
      ];
      mimeTypes = [
        "application/x-renew"
        "application/x-renew-net"
        "application/x-renew-drawing"
        "application/x-renew-interactiondiagram"
        "application/x-renew-autosave"
        "application/x-renew-lola"
        "application/x-renew-state"
        "application/pnml+xml"
        "application/x-renew-sns"
      ];
    })
  ];

  meta = {
    description = "Java-based multi-formalism editor and simulator that provides a flexible modeling approach based on, but not limited to, reference nets";
    longDescription = ''
      Renew is a Java-based multi-formalism editor and simulator that provides a flexible modeling approach based on, but not limited to, reference nets.

      [Petri nets](https://www.informatik.uni-hamburg.de/TGI/PetriNets/) are a well established means to describe concurrent systems.
      Over the years, numerous extensions to the basic formalism have been proposed to account for abstract data types, object-orientation, hierarchies or new arc types.

      Among them is the _reference nets_ formalism, where tokens can be references to arbitrary objects, especially other nets, thus allowing nested net models.
      It allows Java inscriptions, has built-in List and Tuple types, offers test, inhibitor and flexible arcs and has a powerful synchronization mechanism.
    '';
    homepage = "http://renew.de";
    changelog = "https://www.informatik.uni-hamburg.de/TGI/renew/history.html";
    license = lib.licenses.lgpl21;
    platforms = jdk.meta.platforms;
    mainProgram = "renew";
  };
})
