{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  nix-update-script,
  autoconf,
  autoPatchelfHook,
  bashInteractive,
  ensureNewerSourcesForZipFilesHook,
  gnumake,
  jdk21,
  perl,
  pkg-config,
  unzip,
  zip,
  zlib,
  alsa-lib,
  cpio,
  cups,
  file,
  fontconfig,
  freetype,
  giflib,
  gmp,
  libjpeg,
  libx11,
  libxext,
  libxrandr,
  libxrender,
  libxi,
  libxinerama,
  libxt,
  libxtst,
  mpfr,
  jre-generate-cacerts,
  cacert,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "openjml";
  version = "21.0.30";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "OpenJML";
    repo = "OpenJML";
    tag = finalAttrs.version;
    hash = "sha256-m34PsQR9qMyEO+mK62f/HaKhX/2y5kY7bPKlXJlop10=";
  };

  sourceRoot = "workspace";

  patches = [ ./0001-hotspot-rename-uabs-to-g_uabs.patch ];

  unpackPhase = ''
    runHook preUnpack

    mkdir -p workspace

    cp -r ${finalAttrs.src} workspace/OpenJML
    cp -r ${finalAttrs.passthru.specs} workspace/Specs
    cp -r ${finalAttrs.passthru.annotations} workspace/JMLAnnotations
    cp -r ${finalAttrs.passthru.solvers} workspace/Solvers
    cp -r ${finalAttrs.passthru.demo} workspace/OpenJMLDemo
    cp -r ${finalAttrs.passthru.documentation} workspace/openjml.github.io

    mkdir -p workspace/OpenJMLlsp/libs
    cp ${finalAttrs.passthru.lsp4j} workspace/OpenJMLlsp/libs/org.eclipse.lsp4j-1.0.0.jar
    cp ${finalAttrs.passthru.lsp4j-jsonrpc} workspace/OpenJMLlsp/libs/org.eclipse.lsp4j.jsonrpc-1.0.0.jar

    chmod -R u+w workspace

    runHook postUnpack
  '';

  postPatch = ''
    patchShebangs OpenJML/tools
    patchShebangs OpenJML/OpenJMLsrc
    patchShebangs OpenJML/OpenJMLlsp

    cat >> OpenJML/OpenJMLsrc/Makefile <<'EOF'

    .FORCE:
    EOF

    substituteInPlace OpenJML/OpenJMLsrc/Makefile \
      --replace-fail ".PHONY:" \
      ".PHONY: .FORCE" \
      --replace-fail '$(MAKE) openjml-lsp' \
      "" \
      --replace-fail '@cp build/*/jdk/modules/java.base/org/jmlspecs/runtime/*.class $(TEMPLIB)/org/jmlspecs/runtime' \
      'cp -r ../../JMLAnnotations/src/org/jmlspecs/annotation $(TEMPLIB)/org/jmlspecs/ \
      && cp -r ../../Specs/specs/org/jmlspecs/runtime $(TEMPLIB)/org/jmlspecs/ \
      && ${jdk21}/bin/javac -d $(TEMPLIB) $$(find $(TEMPLIB)/org/jmlspecs -name "*.java")' \
      --replace-fail '@cp build/*/jdk/modules/java.base/org/jmlspecs/annotation/*.class $(TEMPLIB)/org/jmlspecs/annotation' \
      "" \
      --replace-fail 'f=$$(echo build/*release/jdk/release);' \
      'for d in build/*release/jdk/release build/*release/images/jdk/release; do if [ -f "$$d" ]; then f="$$d"; break; fi; done;'

    substituteInPlace OpenJML/OpenJMLlsp/Makefile \
      --replace-fail "curl" "true # "
  '';

  nativeBuildInputs = [
    autoconf
    autoPatchelfHook
    bashInteractive
    ensureNewerSourcesForZipFilesHook
    gnumake
    jdk21
    perl
    pkg-config
    unzip
    zip
    zlib
  ];

  buildInputs = [
    alsa-lib
    cpio
    file
    cups
    fontconfig
    freetype
    giflib
    gmp
    libjpeg
    libx11
    libxext
    libxrandr
    libxrender
    libxi
    libxinerama
    libxt
    libxtst
    mpfr
    stdenv.cc.cc.lib
  ];

  configureFlags = [
    "READELF=${stdenv.cc.targetPrefix}readelf"
    "AR=${stdenv.cc.targetPrefix}ar"
    "STRIP=${stdenv.cc.targetPrefix}strip"
    "NM=${stdenv.cc.targetPrefix}nm"
    "OBJDUMP=${stdenv.cc.targetPrefix}objdump"
    "OBJCOPY=${stdenv.cc.targetPrefix}objcopy"
    "--with-boot-jdk=${jdk21.home}"
    "--enable-unlimited-crypto"
    "--with-native-debug-symbols=internal"
    "--with-stdc++lib=dynamic"
    "--with-zlib=system"
    "--with-giflib=system"
  ];

  preConfigure = ''
    pushd OpenJML/OpenJMLsrc
    configureFlags+=("--with-jobs=''${NIX_BUILD_CORES}")

    mkdir "$NIX_BUILD_TOP/cacerts-gen"
    pushd "$NIX_BUILD_TOP/cacerts-gen"
    JAVA_TOOL_OPTIONS="-Dkeystore.pkcs12.certProtectionAlgorithm=NONE -Dkeystore.pkcs12.macAlgorithm=NONE" \
      ${jre-generate-cacerts} ${jdk21.home}/bin/keytool ${cacert}/etc/ssl/certs/ca-bundle.crt
    popd
    configureFlags+=("--with-cacerts-file=$NIX_BUILD_TOP/cacerts-gen/cacerts")
  '';

  makeFlags = [ "release" ];

  # call make manually to prevent jdk from seeing a q/p in the store path and incorrectly assuming make gets called with `-qp`
  buildPhase = ''
    runHook preBuild
    make ${lib.escapeShellArgs finalAttrs.makeFlags}
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/openjml $out/bin
    unzip release-temp/openjml.zip -d $out/share/openjml
    ln -s ../share/openjml/openjml $out/bin/openjml

    runHook postInstall
  '';

  env = {
    NIX_CFLAGS_COMPILE = "-Wno-error";

    NIX_LDFLAGS = lib.concatStringsSep " " [
      "-lfontconfig"
      "-lcups"
      "-lXinerama"
      "-lXrandr"
      "-lmagic"
    ];
  };

  doCheck = false;
  doInstallCheck = false;
  dontAutoPatchelf = true;

  postFixup = ''
    autoPatchelf $out/share/openjml/Solvers-linux
  '';

  passthru = {
    updateScript = nix-update-script { };
    specs = fetchFromGitHub {
      owner = "OpenJML";
      repo = "Specs";
      rev = "e71468031475d91b728e0207c223953f844da4d4";
      hash = "sha256-LtnsaPNlf+C5FY5XbsweWArI8E04CsIrPBJW78Uw65Y=";
    };
    demo = fetchFromGitHub {
      owner = "OpenJML";
      repo = "OpenJMLDemo";
      tag = "release/0.8.59";
      hash = "sha256-F3bmuqjdOe+Tz/LBAvSxS23dlvBuKxWAPcyw3TUhNF8=";
    };
    solvers = fetchFromGitHub {
      owner = "smtlib";
      repo = "Solvers";
      rev = "61f3d4aa142075db17972a5f2ac35b7deeb11029";
      hash = "sha256-mvbmyOTZw0ADOejsDoM3b88GDvqkQIq+WEdtI2j9z7o=";
    };
    annotations = fetchFromGitHub {
      owner = "OpenJML";
      repo = "JMLAnnotations";
      tag = "release/0.8.59";
      hash = "sha256-Vg1kLbMachcnXA/L9f4wgKhJvLblkPMmTk/Y6L+77MA=";
    };
    documentation = fetchFromGitHub {
      owner = "OpenJML";
      repo = "openjml.github.io";
      rev = "20f2f42fa6de9e431ea89668a6b612018d91b1ce";
      hash = "sha256-11lXquz8LNsAOj5W2v5KYhbLA6jpoEgObO78ECB6x9A=";
    };
    lsp4j = fetchurl {
      url = "https://repo1.maven.org/maven2/org/eclipse/lsp4j/org.eclipse.lsp4j/1.0.0/org.eclipse.lsp4j-1.0.0.jar";
      hash = "sha256-zNeIk/rMa/zDWdVsugXT1bhetB5MQNS0IVykXbX0Ftk=";
    };
    lsp4j-jsonrpc = fetchurl {
      url = "https://repo1.maven.org/maven2/org/eclipse/lsp4j/org.eclipse.lsp4j.jsonrpc/1.0.0/org.eclipse.lsp4j.jsonrpc-1.0.0.jar";
      hash = "sha256-lkf+sFJL92PIeOEquHimhBArgczLP3f+7L7HCdVPm7s=";
    };
  };

  meta = {
    description = "Java compiler and verifier with Java Modeling Language (JML) support";
    homepage = "https://github.com/OpenJML/OpenJML";
    changelog = "https://github.com/OpenJML/OpenJML/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "openjml";
    platforms = lib.platforms.linux;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
      binaryNativeCode
    ];
  };
})
