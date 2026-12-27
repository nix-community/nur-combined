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
nix run github:qrcode-ai-com/nix-packages -- market.jpg --plain --budget-ms 0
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
qr_code	https://qrcode-ai.com
data_matrix	CRATE-07
aztec	PAID 14.50
ean13	2400612002405
code128	48120612
```

`--plain` prints one line for each code: its format, a tab and its text. It escapes any control character a code may hold.

The first run compiles the program once, in about three minutes on 16 cores; the next runs start at once. The photo stays on your computer.

This film shows the same command on Linux, installed with Snap instead of Nix, reading a photo with five codes. It lasts 32 seconds: [watch it on YouTube](https://www.youtube.com/watch?v=xjEwnzV0dQE), with captions in 40 languages.

[![Film: qrscan reads the QR code, the two barcodes, the Data Matrix and the Aztec code of a market table with one command](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/films/qrscan.jpg?v=e34ad55f0ae9)](https://www.youtube.com/watch?v=xjEwnzV0dQE)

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
| `unexpected argument '--plain'` | The program is older than 0.15.0. Run `nix profile upgrade --all`, or add `--refresh` to `nix run`. |
| `"detections":[]` for a picture that shows a code | Crop closer, use a sharper photo, and read [why a code does not scan](https://qrcode-ai-com.gitbook.io/qrcode-barcode-scanner/fix-a-code/code-not-scanning). |

Report a scanning problem in the [scanner repository](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/issues), and a Nix problem [in this one](https://github.com/qrcode-ai-com/nix-packages/issues).

## What it reads

QR Code, Micro QR and rMQR; Data Matrix, Aztec, PDF417 and MaxiCode; EAN-13, EAN-8, UPC-A and UPC-E; Code 128, Code 39, Code 93, Codabar, ITF, Telepen and the GS1 DataBar family. The [supported formats](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust#supported-formats) section states the known limits.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/brand/formats-dark.gif?v=5ff78a54fe52">
    <img src="https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/brand/formats-light.gif?v=e1461b6e7066" alt="The codes the scanner reads, in four families: QR codes on a museum placard, matrix and stacked codes such as Aztec on a boarding pass, retail barcodes such as EAN-13 on a can, and other linear barcodes such as Code 39 on a tool case" width="100%">
  </picture>
</p>

## Learn more, or try it in a browser

The [QR code scanner command line guide](https://qrcode-ai.com/en-US/qr-code-scanner/cli) and the [barcode scanner command line guide](https://qrcode-ai.com/en-US/barcode-scanner/cli) explain every option and every field of the report.

To read one code without installing anything, open the [QR code scanner](https://qrcode-ai.com/en-US/qr-code-scanner) or the [barcode scanner](https://qrcode-ai.com/en-US/barcode-scanner) in a browser. With a phone, scan by hand with the [QR code scanner app](https://qrcode-ai.com/en-US/qr-code-scanner/app) or the [barcode scanner app](https://qrcode-ai.com/en-US/barcode-scanner/app).

To make a code to test with, use the [QR code generator](https://qrcode-ai.com/en-US/qr-code-generator) or the [barcode generator](https://qrcode-ai.com/en-US/barcode-generator). Both come from [QR Code AI](https://qrcode-ai.com/en-US), which maintains this repository.

<!-- qrcode-ai-readme-actions:v2 -->

### Ask AI

[![ChatGPT](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/chatgpt-v2.svg)](https://chatgpt.com/?q=How%20do%20I%20add%20qrscan%20to%20my%20NixOS%20flake%20and%20read%20an%20image%20with%20it%3F%20This%20is%20about%20QR%20Code%20%26%20Barcode%20Scanner%20for%20Nix%20and%20NixOS%2C%20open%20source%20and%20published%20by%20QR%20Code%20AI.%20Provided%20README%20context%20%28verify%20against%20the%20sources%29%3A%20qrscan%20reads%20QR%20codes%2C%20Data%20Matrix%20and%20barcodes%20from%20image%20files%20and%20prints%20a%20JSON%20report.%20This%20repository%20builds%20it%20with%20Nix%20from%20the%20source%20of%20each%20release.%20Read%20the%20public%20pages%20below%20first%20and%20cite%20them%3B%20if%20a%20page%20is%20unavailable%20or%20a%20fact%20cannot%20be%20checked%2C%20say%20so.%20Give%20me%20the%20shortest%20example%20that%20works%20and%20the%20output%20I%20should%20see%2C%20then%20the%20limits%20and%20the%20license.%20Do%20not%20invent%20installation%20commands%2C%20benchmark%20results%20or%20comparisons.%20Answer%20in%20my%20language.%20Public%20sources%3A%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fnix-packages%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fqrcode-barcode-scanner-rust%20https%3A%2F%2Fqrcode-ai-com.gitbook.io%2Fqrcode-barcode-scanner%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fqr-code-scanner%2Fcli%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fbarcode-scanner%2Fcli)
[![Claude](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/claude-v2.svg)](https://claude.ai/new?q=How%20do%20I%20add%20qrscan%20to%20my%20NixOS%20flake%20and%20read%20an%20image%20with%20it%3F%20This%20is%20about%20QR%20Code%20%26%20Barcode%20Scanner%20for%20Nix%20and%20NixOS%2C%20open%20source%20and%20published%20by%20QR%20Code%20AI.%20Provided%20README%20context%20%28verify%20against%20the%20sources%29%3A%20qrscan%20reads%20QR%20codes%2C%20Data%20Matrix%20and%20barcodes%20from%20image%20files%20and%20prints%20a%20JSON%20report.%20This%20repository%20builds%20it%20with%20Nix%20from%20the%20source%20of%20each%20release.%20Read%20the%20public%20pages%20below%20first%20and%20cite%20them%3B%20if%20a%20page%20is%20unavailable%20or%20a%20fact%20cannot%20be%20checked%2C%20say%20so.%20Give%20me%20the%20shortest%20example%20that%20works%20and%20the%20output%20I%20should%20see%2C%20then%20the%20limits%20and%20the%20license.%20Do%20not%20invent%20installation%20commands%2C%20benchmark%20results%20or%20comparisons.%20Answer%20in%20my%20language.%20Public%20sources%3A%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fnix-packages%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fqrcode-barcode-scanner-rust%20https%3A%2F%2Fqrcode-ai-com.gitbook.io%2Fqrcode-barcode-scanner%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fqr-code-scanner%2Fcli%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fbarcode-scanner%2Fcli)
[![Gemini](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/gemini-v2.svg)](https://gemini.google.com/)
[![Grok](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/grok-v2.svg)](https://grok.com/?q=How%20do%20I%20add%20qrscan%20to%20my%20NixOS%20flake%20and%20read%20an%20image%20with%20it%3F%20This%20is%20about%20QR%20Code%20%26%20Barcode%20Scanner%20for%20Nix%20and%20NixOS%2C%20open%20source%20and%20published%20by%20QR%20Code%20AI.%20Provided%20README%20context%20%28verify%20against%20the%20sources%29%3A%20qrscan%20reads%20QR%20codes%2C%20Data%20Matrix%20and%20barcodes%20from%20image%20files%20and%20prints%20a%20JSON%20report.%20This%20repository%20builds%20it%20with%20Nix%20from%20the%20source%20of%20each%20release.%20Read%20the%20public%20pages%20below%20first%20and%20cite%20them%3B%20if%20a%20page%20is%20unavailable%20or%20a%20fact%20cannot%20be%20checked%2C%20say%20so.%20Give%20me%20the%20shortest%20example%20that%20works%20and%20the%20output%20I%20should%20see%2C%20then%20the%20limits%20and%20the%20license.%20Do%20not%20invent%20installation%20commands%2C%20benchmark%20results%20or%20comparisons.%20Answer%20in%20my%20language.%20Public%20sources%3A%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fnix-packages%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fqrcode-barcode-scanner-rust%20https%3A%2F%2Fqrcode-ai-com.gitbook.io%2Fqrcode-barcode-scanner%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fqr-code-scanner%2Fcli%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fbarcode-scanner%2Fcli)
[![Perplexity](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/perplexity-v2.svg)](https://www.perplexity.ai/?q=How%20do%20I%20add%20qrscan%20to%20my%20NixOS%20flake%20and%20read%20an%20image%20with%20it%3F%20This%20is%20about%20QR%20Code%20%26%20Barcode%20Scanner%20for%20Nix%20and%20NixOS%2C%20open%20source%20and%20published%20by%20QR%20Code%20AI.%20Provided%20README%20context%20%28verify%20against%20the%20sources%29%3A%20qrscan%20reads%20QR%20codes%2C%20Data%20Matrix%20and%20barcodes%20from%20image%20files%20and%20prints%20a%20JSON%20report.%20This%20repository%20builds%20it%20with%20Nix%20from%20the%20source%20of%20each%20release.%20Read%20the%20public%20pages%20below%20first%20and%20cite%20them%3B%20if%20a%20page%20is%20unavailable%20or%20a%20fact%20cannot%20be%20checked%2C%20say%20so.%20Give%20me%20the%20shortest%20example%20that%20works%20and%20the%20output%20I%20should%20see%2C%20then%20the%20limits%20and%20the%20license.%20Do%20not%20invent%20installation%20commands%2C%20benchmark%20results%20or%20comparisons.%20Answer%20in%20my%20language.%20Public%20sources%3A%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fnix-packages%20https%3A%2F%2Fgithub.com%2Fqrcode-ai-com%2Fqrcode-barcode-scanner-rust%20https%3A%2F%2Fqrcode-ai-com.gitbook.io%2Fqrcode-barcode-scanner%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fqr-code-scanner%2Fcli%20https%3A%2F%2Fqrcode-ai.com%2Fen-US%2Fbarcode-scanner%2Fcli)
[![Copilot](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/copilot-v2.svg)](https://copilot.com/)
[![DeepSeek](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/deepseek-v2.svg)](https://chat.deepseek.com/)
[![Meta AI](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/meta-ai-v2.svg)](https://www.meta.ai/)
[![Qwen](https://raw.githubusercontent.com/qrcode-ai-com/qrcode-barcode-scanner-rust/main/docs/assets/actions/qwen-v2.svg)](https://qwen.ai/)

ChatGPT, Claude, Grok and Perplexity open with a question about this page. For Gemini, Copilot, DeepSeek, Meta AI and Qwen, paste the prompt below. Sign-in may be required. Check the answer against the documentation.

<details>
<summary>Copy the plain-text prompt</summary>

Use the code block's copy control, or select its complete text, then paste it into your assistant.

```text
How do I add qrscan to my NixOS flake and read an image with it? This is about QR Code & Barcode Scanner for Nix and NixOS, open source and published by QR Code AI. Provided README context (verify against the sources): qrscan reads QR codes, Data Matrix and barcodes from image files and prints a JSON report. This repository builds it with Nix from the source of each release. Read the public pages below first and cite them; if a page is unavailable or a fact cannot be checked, say so. Give me the shortest example that works and the output I should see, then the limits and the license. Do not invent installation commands, benchmark results or comparisons. Answer in my language. Public sources: https://github.com/qrcode-ai-com/nix-packages https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust https://qrcode-ai-com.gitbook.io/qrcode-barcode-scanner https://qrcode-ai.com/en-US/qr-code-scanner/cli https://qrcode-ai.com/en-US/barcode-scanner/cli
```

</details>

<!-- /qrcode-ai-readme-actions:v2 -->

## How the package is built

[package.nix](pkgs/qrcode-barcode-scanner/package.nix) downloads the source archive of the release, checks its hash, and compiles only the `qrscan` program with the exact crates of its `Cargo.lock`. The build then scans a test image in three profiles and stops if a code is missing. The [build workflow](https://github.com/qrcode-ai-com/nix-packages/actions/workflows/build.yml) repeats it on the three systems. `update.sh VERSION` moves the package to a new [release](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases); the [changelog](https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/blob/main/CHANGELOG.md) says what each version changes.

## License

The Nix files of this repository are under the [MIT License](LICENSE). The scanner itself is `MIT AND Apache-2.0 AND ISC`: MIT for the project's own code, Apache-2.0 for the GS1 tables and the reader code derived from rxing, ISC for the parts of the QR code search that come from quirc. The package installs the license texts and the GS1 `NOTICE` with the command.

Maintained by **Thibaut Mélen & Nicolas Cella** for **QR Code AI**, a product of **SuperNovae Studio**.
