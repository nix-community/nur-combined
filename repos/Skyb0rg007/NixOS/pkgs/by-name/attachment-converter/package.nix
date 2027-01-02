{
  lib,
  stdenv,
  bashNonInteractive,
  fetchFromGitHub,
  fetchurl,
  ocaml,
  ocaml-ng,
  versionCheckHook,
  makeWrapper,
  libreoffice,
  pandoc,
  vips,
  ghostscript,
  imagemagick,
  poppler-utils,
  nix-update-script,
}:
let
  baseOcamlPackages = ocaml-ng.ocamlPackages_4_14;
  ocamlPackages = baseOcamlPackages.overrideScope (
    self: super: {
      keith-prelude = self.callPackage ./keith-prelude.nix { };
      # The GnuTLS bindings do not compile against nettle 4, and only netstring
      # is needed here.
      ocamlnet = (super.ocamlnet.override { gnutls = null; }).overrideAttrs (old: {
        preConfigure = lib.replaceStrings [ "-enable-gnutls" ] [ "-disable-gnutls" ] old.preConfigure;
      });
    }
  );

  # See lib/package.ml
  converters = [
    libreoffice
    pandoc
    vips
    imagemagick
    ghostscript
    poppler-utils
  ];
in
ocamlPackages.buildDunePackage (finalAttrs: {
  pname = "attachment-converter";
  version = "0.2.2";

  minimalOCamlVersion = "4.14";

  src = fetchFromGitHub {
    owner = "uchicago-library";
    repo = "attachment-converter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-J2C6cDwGh3cEE+4B+ziYtfbxvkAZ/JHxetJ+AD7gnaQ=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  postPatch = ''
    substituteInPlace dune --replace-fail "-ccopt -static" ""
    substituteInPlace lib/configuration.ml \
      --replace-fail "/usr/lib/attachment-converter/scripts/" \
                     "$out/lib/attachment-converter/scripts/"
  '';

  doCheck = true;
  checkInputs = [ ocamlPackages.ounit2 ];
  # The tests check that the converters are available
  nativeCheckInputs = converters;

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  nativeBuildInputs = [ makeWrapper ];

  buildInputs = [
    bashNonInteractive # conversion scripts
    ocamlPackages.cmdliner
    ocamlPackages.keith-prelude
    ocamlPackages.mrmime
    ocamlPackages.ocamlnet
    ocamlPackages.prettym
    ocamlPackages.re
  ];

  postInstall = ''
    install -d $out/lib/attachment-converter/scripts
    install -m 755 ./conversion-scripts/*.sh $out/lib/attachment-converter/scripts
    wrapProgram $out/bin/attc \
      --prefix PATH : ${lib.makeBinPath converters}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version-regex=^v([0-9.]+)$" ];
  };

  meta = {
    homepage = "https://dldc.lib.uchicago.edu/open/attachment-converter/";
    description = "Tool for converting email attachments' formats";
    license = lib.licenses.gpl3Plus;
    mainProgram = "attc";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
