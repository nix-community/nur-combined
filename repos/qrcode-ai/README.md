<p align="center">
  <a href="https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/qrcode-ai-com/.github/main/profile/assets/banner-cli-dark.gif?v=42c69ec66215">
      <img src="https://raw.githubusercontent.com/qrcode-ai-com/.github/main/profile/assets/banner-cli-light.gif?v=b05b1c90c0a4" alt="QR Code &amp; Barcode Scanner CLI: qrscan commands in a terminal, and a QR code and a barcode being read" width="100%">
    </picture>
  </a>
</p>

# QR Code & Barcode Scanner for Nix and NixOS

`qrscan` reads QR codes, Data Matrix and barcodes from image files and prints a JSON report. This repository builds it with Nix from the source of each release, on Linux (x86_64 and aarch64) and on a Mac with Apple silicon.

## Try it without installing

Flakes must be enabled in your Nix configuration.

```sh
curl -fLO https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/scenes/market.jpg
nix run github:qrcode-ai-com/nix-packages -- --budget-ms 0 market.jpg | jq -ac '.detections[] | [.symbology, .content.text]'
```

<p align="center">
  <a href="https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/blob/main/docs/assets/scenes/README.md">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/brand/five-codes-dark.jpg?v=c7f0a8f02ed0">
      <img src="https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/brand/five-codes-light.jpg?v=49a6a7bb0f1f" alt="A market table photographed from above and the five codes the scanner read in it: a QR code on a pesto tag, a Data Matrix on a basil card, an Aztec code and a Code 128 on a receipt, and an EAN-13 on a lime sticker" width="100%">
    </picture>
  </a>
</p>

```text
["qr_code","https://qrcode-ai.com"]
["data_matrix","CRATE-07"]
["aztec","PAID 14.50"]
["ean13","2400612002405"]
["code128","48120612"]
```

The first run compiles the program once, so it takes a while; the next runs start at once. The photo stays on your computer.

## Install it

In your profile:

```sh
nix profile install github:qrcode-ai-com/nix-packages
```

In a NixOS or Home Manager flake, add the input and the package:

```nix
{
  inputs.qrcode-ai.url = "github:qrcode-ai-com/nix-packages";

  # then, in a module that receives inputs and pkgs:
  # environment.systemPackages = [ inputs.qrcode-ai.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
```

Without flakes:

```sh
nix-env -f https://github.com/qrcode-ai-com/nix-packages/archive/main.tar.gz -iA qrcode-barcode-scanner
```

`nix profile upgrade` moves it to the newest release, and `nix profile remove` removes it.

### From the Nix User Repository

The package is also in the [Nix User Repository](https://github.com/nix-community/NUR), under the name `qrcode-ai`:

```sh
nix run github:nix-community/NUR#repos.qrcode-ai.qrcode-barcode-scanner -- --budget-ms 0 market.jpg
```

If your configuration already has the NUR overlay, add the package by its name:

```nix
environment.systemPackages = [ pkgs.nur.repos.qrcode-ai.qrcode-barcode-scanner ];
```

## Use it in a script

`qrscan market.jpg` alone prints the full report, with the place of each code in the picture. `qrscan --pretty market.jpg` prints a short summary for a person. The exit code says what happened:

| Exit code | Meaning |
|---|---|
| 0 | At least one code was read |
| 1 | The picture was read, and no code was found |
| 2 | The picture could not be opened or decoded |

The [command line tutorial](https://qrcode-ai-com.gitbook.io/qrcode-barcode-scanner/tutorials/command-line) turns a folder of photos into a CSV file.

## If something goes wrong

| What you see | What to do |
|---|---|
| `experimental Nix feature 'nix-command' is disabled` | Add `experimental-features = nix-command flakes` to `nix.conf`, or use the command without flakes above. |
| `jq: command not found` | Run it from Nix too: `nix shell nixpkgs#jq`. |
| `"detections":[]` for a picture that shows a code | Crop closer, use a sharper photo, and read [why a code does not scan](https://qrcode-ai-com.gitbook.io/qrcode-barcode-scanner/fix-a-code/code-not-scanning). |

Report a scanning problem in the [scanner repository](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/issues), and a Nix problem [in this one](https://github.com/qrcode-ai-com/nix-packages/issues).

## What it reads

QR Code, Micro QR and rMQR; Data Matrix, Aztec, PDF417 and MaxiCode; EAN-13, EAN-8, UPC-A and UPC-E; Code 128, Code 39, Code 93, Codabar, ITF, Telepen and the GS1 DataBar family. The [supported formats](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust#supported-formats) section states the known limits.

## Learn more, or try it in a browser

The [QR code scanner command line guide](https://qrcode-ai.com/en-US/qr-code-scanner/cli) and the [barcode scanner command line guide](https://qrcode-ai.com/en-US/barcode-scanner/cli) explain every option and every field of the report.

To read one code without installing anything, open the [QR code scanner](https://qrcode-ai.com/en-US/qr-code-scanner) or the [barcode scanner](https://qrcode-ai.com/en-US/barcode-scanner) in a browser. To make a code to test with, use the [QR code generator](https://qrcode-ai.com/en-US/qr-code-generator) or the [barcode generator](https://qrcode-ai.com/en-US/barcode-generator).

## How the package is built

[package.nix](pkgs/qrcode-barcode-scanner/package.nix) downloads the source archive of the release, checks its hash, and compiles only the `qrscan` program with the exact crates of its `Cargo.lock`. The build then scans a test image in three profiles and stops if a code is missing. The [build workflow](https://github.com/qrcode-ai-com/nix-packages/actions/workflows/build.yml) repeats it on the three systems. `update.sh VERSION` moves the package to a new [release](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases); the [changelog](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/blob/main/CHANGELOG.md) says what each version changes.

## License

The Nix files of this repository are under the [MIT License](LICENSE). The scanner itself is `MIT AND Apache-2.0`: MIT for the project's own code, Apache-2.0 for the GS1 tables and the reader code it retains. The package installs the license texts and the GS1 `NOTICE` with the command.

Maintained by **Thibaut Mélen & Nicolas Cella** for **QR Code AI**, a product of **SuperNovae Studio**.
