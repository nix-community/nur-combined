{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  libGL,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  rustc,
  vulkan-loader,
  wayland,
}:

let
  # Pinned by .github/workflows/release.yml; embedded for Japanese and Arabic text.
  craftFonts = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-fonts";
    rev = "b076417b5880bd4154bd22f00695b1d28c6bea83";
    hash = "sha256-jZ3VBAJDofB6RvsS7GGV5lLT4xiShIjpz5XHBCD2oUc=";
  };

  # Interface translations, pinned by craft-i18n.rev and embedded by crates/ui-egui/build.rs.
  craftI18n = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-i18n";
    rev = "866aff71dd63d8369eb100b9c432b5af1400c22a";
    hash = "sha256-QJOvvvch76mGULeU9SDe9MA31TKH3DiiwfzOaDLZK3E=";
  };

  # OCR models listed in ATTRIBUTION.toml, normally fetched by `cargo xtask models`.
  ocrModels = {
    "text-detection.onnx" = fetchurl {
      url = "https://ocrs-models.s3-accelerate.amazonaws.com/text-detection.onnx";
      sha256 = "a917b23dbd9524b465df7e922641b3ff2981623df4ded5a0234004ef2fee7cfe";
    };
    "text-recognition.onnx" = fetchurl {
      url = "https://ocrs-models.s3-accelerate.amazonaws.com/text-recognition.onnx";
      sha256 = "86c145c2edb96c8caed5b1ebb8f44d706408922211451c309c625157dd6061c5";
    };
  };

  # Windowing and GPU libraries are loaded with dlopen at runtime.
  runtimeLibs = [
    libGL
    libx11
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pdfcraft";
  version = "0.23.2";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "pdfcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vtTyfe4I65pcPxSBg9jaXex8LF9s23sFitPBT3/GXOw=";
  };

  cargoHash = "sha256-XmJ1BXzxoIokmqZmYdVOMMfn2XkcVBwjH9N8ZlraGOs=";

  postPatch = ''
    # Cargo.lock records these [patch.crates-io] entries as unused, so they are not
    # vendored and offline resolution would fail to find them.
    sed -i -E '/^(krilla|egui_demo_lib|egui_inspection|egui_system_font_provider) = /d' Cargo.toml

    # nixpkgs' rustc links LLVM 21, which rejects stdarch's `_mm512_dpbusd_epi32`.
    # Emit the instruction with inline asm, as rten-gemm's x86_64 kernel already does.
    i8dot="$(find "$cargoDepsCopy" -type f -path '*/rten-gemm-*/src/i8dot.rs' -print -quit)"

    if [[ -z "$i8dot" ]]; then
      echo "could not locate rten-gemm in $cargoDepsCopy" >&2
      exit 1
    fi

    substituteInPlace "$i8dot" \
      --replace-fail \
        "use std::arch::x86_64::_mm512_dpbusd_epi32;" \
        "" \
      --replace-fail \
        "_mm512_dpbusd_epi32(acc.0, a.0, b.0).into()" \
        "{ let mut c = acc.0; std::arch::asm!(\"vpdpbusd {c}, {a}, {b}\", c = inout(zmm_reg) c, a = in(zmm_reg) a.0, b = in(zmm_reg) b.0, options(pure, nomem, nostack)); c.into() }"
  '';

  cargoBuildFlags = [
    "-p"
    "pdfcraft"
    "-p"
    "pdfcraft-cli"
  ];

  env = {
    CRAFT_FONTS_DIR = craftFonts;
    CRAFT_FONTS_REQUIRED = "1";
    CRAFT_I18N_DIR = craftI18n;
    CRAFT_I18N_REQUIRED = "1";
  };

  # nixpkgs' cargo setup hook asks aws-lc-sys for a system AWS-LC, but pdfcraft
  # needs the bundled build: the system library aborts before main.
  # https://github.com/storytold/pdfcraft/issues/2916
  preBuild = ''
    unset AWS_LC_SYS_USE_SYSTEM
  '';

  doCheck = false;

  postInstall = ''
    appId=ai.storyteller.pdfcraft
    install -Dm644 packaging/linux/$appId.desktop -t $out/share/applications
    install -Dm644 packaging/linux/$appId.mime.xml $out/share/mime/packages/$appId.xml
    mkdir -p $out/share/icons
    cp -R assets/app-icon/hicolor $out/share/icons/

    mkdir -p $out/share/pdfcraft/models
    ${lib.concatStrings (
      lib.mapAttrsToList (name: model: ''
        ln -s ${model} $out/share/pdfcraft/models/${name}
      '') ocrModels
    )}
  '';

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} $out/bin/pdfcraft
  '';

  passthru = { inherit craftFonts craftI18n ocrModels; };

  meta = {
    description = "Open-source PDF reader and editor written in pure Rust";
    homepage = "https://getartcraft.com/apps/pdfcraft";
    changelog = "https://github.com/storytold/pdfcraft/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "pdfcraft";
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # Pretrained OCR models
    ];
    maintainers = [
      {
        name = "Souheab";
        github = "Souheab";
        githubId = 85948717;
      }
    ];
    platforms = lib.platforms.linux;
    # The workspace declares `rust-version = "1.95"`.
    broken = lib.versionOlder rustc.version "1.95";
  };
})
