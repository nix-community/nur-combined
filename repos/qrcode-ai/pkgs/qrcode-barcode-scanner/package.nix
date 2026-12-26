# qrscan, built from the source archive of its release. update.sh moves the version, the hash
# and Cargo.lock together. Cargo.lock is a copy of the file inside that archive, so that Nix can
# read the list of crates without building anything first.
{
  lib,
  rustPlatform,
  fetchurl,
}:

rustPlatform.buildRustPackage rec {
  pname = "qrcode-barcode-scanner";
  version = "0.15.0";

  src = fetchurl {
    url = "https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases/download/v${version}/qrcode-barcode-scanner-cli-${version}-source.tar.gz";
    hash = "sha256-zod8AJthX7PCnGLT5pdGr5Enfxv7aE7fPucQs98+FlU=";
  };

  cargoLock.lockFile = ./Cargo.lock;

  # The archive holds the whole workspace; only the qrscan crate is built and tested. The release
  # profile of the workspace stays as it is: it checks integer overflow in the reader, and the
  # scanner catches reader panics, so panic=abort must not be set.
  cargoBuildFlags = [
    "--package"
    "qrcode-barcode-scanner-cli"
  ];
  cargoTestFlags = cargoBuildFlags;

  postInstall = ''
    install -Dm644 -t "$out/share/licenses/qrcode-barcode-scanner" \
      LICENSE LICENSING.md crates/qrcode-ai-scanner/LICENSE-APACHE-2.0 \
      crates/qrcode-ai-scanner/THIRD-PARTY.md crates/qrcode-ai-gs1/NOTICE
  '';

  # The test image holds a QR code and a Code 128: every profile must read both.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    for profile in fast frame full; do
      $out/bin/qrscan --profile "$profile" --budget-ms 0 \
        fixtures/symbology/mixed-code128-qr.png > "scan-$profile.json"
      grep -qF '"symbology": "qr_code"' "scan-$profile.json"
      grep -qF '"text": "STOCK-4827"' "scan-$profile.json"
    done
    runHook postInstallCheck
  '';

  meta = {
    description = "Read QR codes, Data Matrix and barcodes from images on the command line";
    longDescription = ''
      qrscan reads every QR code and barcode in an image file and prints a JSON report. It works
      offline: no account, no upload and no network access. It reads QR Code, Micro QR, rMQR,
      Data Matrix, Aztec, PDF417, MaxiCode, EAN, UPC, Code 128, Code 39 and other linear barcodes.
    '';
    homepage = "https://qrcode-ai.com/en-US/qr-code-scanner/cli";
    downloadPage = "https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases";
    changelog = "https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases/tag/v${version}";
    license = [
      lib.licenses.mit
      lib.licenses.asl20
      lib.licenses.isc
    ];
    mainProgram = "qrscan";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
