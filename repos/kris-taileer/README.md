# UNpaXer

UNpaXer is a Rust CLI and library for recursive file extraction. It identifies formats by their contents, finds embedded files, and repairs some damaged headers.

The built-in decoders are tested on Linux x86-64, Windows x86-64, and macOS Apple Silicon. [Cross-platform CI](.github/workflows/ci.yml)

## Quick start

If the release includes a package for your platform, extract it and run `./unpaxer --native-only unknown.bin -o extracted` from the package directory. In Windows PowerShell, use `.\unpaxer.exe`. [GitHub Releases](https://github.com/Kris-Taileer/UNpaXer/releases)

## Build from source

Install Rust, a C compiler, and the libarchive and libjpeg development packages. On Ubuntu, the library packages are `libarchive-dev` and `libjpeg-dev`.

<details>
<summary>macOS setup</summary>

With Homebrew and the Xcode command-line tools installed, run these commands in your build shell.

```sh
brew install libarchive jpeg-turbo
export UNPAXER_LIBARCHIVE_DIR="$(brew --prefix libarchive)"
export UNPAXER_LIBJPEG_DIR="$(brew --prefix jpeg-turbo)"
```

</details>

<details>
<summary>Windows setup</summary>

Use the Rust MSVC toolchain and Visual Studio C++ Build Tools. Set `$vcpkg` to your vcpkg installation in PowerShell.

```powershell
$vcpkg = 'C:\vcpkg'
& "$vcpkg\vcpkg.exe" install libarchive libjpeg-turbo --triplet x64-windows
$prefix = Join-Path $vcpkg 'installed\x64-windows'
$env:UNPAXER_LIBARCHIVE_DIR = $prefix
$env:UNPAXER_LIBJPEG_DIR = $prefix
$env:Path = "$prefix\bin;$env:Path"
```

</details>

From the repository root, pass an input file and a new output directory.

```sh
cargo run --release --locked -- --native-only unknown.bin -o extracted
```

The CLI shows an extraction summary and reports if a large input may take a while. Use `--verbose` for per-finding details. `report.json` records each finding's source, status, byte range when known, and any repairs or limits. Extracted files have a SHA-256 hash.

## What it handles today

- Archives and streams including ZIP, TAR, 7z, RAR, gzip, XZ, Zstd, LZ4, and lzop.
- Embedded images, EXIF thumbnails, cover art, and basic steganographic analysis with `--stego`.
- PE resources, embedded PE and ELF, Mach-O/FAT, and recovery of some UPX-packed PE files.
- ISO9660, MBR/GPT, FAT, Android sparse images, FIT firmware, and MIME attachments.

Use `--json` to also print the report to stdout. On Linux, omit `--native-only` to enable optional decoders for media tracks, PDF attachments, installers, filesystems, and more. This requires `bwrap`, `prlimit`, and a format-specific tool such as FFmpeg, qpdf, 7-Zip, innoextract with tar, Sleuth Kit, or UPX.

## License

Copyright © 2026 Kris Taileer. Licensed under [GPL-3.0-or-later](LICENSE). See [NOTICE](NOTICE).

## nix

a flake with pinned dependencies is available for linux x86-64 and macos apple silicon

```sh
nix run github:Kris-Taileer/UNpaXer -- --help
nix build github:Kris-Taileer/UNpaXer
nix run github:Kris-Taileer/UNpaXer#unpaxer-bridge -- --help
nix develop
```

## recipes

build the wrapper from source

```sh
go build -o target/unpaxer-bridge ./cmd/unpaxer-bridge
```

base64, hex and svg text are decoded automatically, use --stego for text carving and pcm wav lsb analysis

```sh
unpaxer --stego sample.wav -o extracted
target/unpaxer-bridge plan -stego -engine ./target/release/unpaxer sample.wav
target/unpaxer-bridge unpack -backend auto -stego -engine ./target/release/unpaxer -output extracted sample.wav
```

the wrapper collects observations from mimetype, sevenzip, zstd and the rust core, picks a route and saves recipe.json
the native route records the decoding steps and their source artifacts
the nix wrapper finds the rust core automatically
for the regular release archive, pass -engine ./unpaxer

svg uses a bounded xml parser, embedded code is never executed
base64 currently handles a complete text artifact up to 1 mib
wav lsb checks the first 8 mib of pcm samples, both bit orders and up to eight separate channels

## Visual and audio analysis

Run `unpaxer --stego input -o results`. The built-in scanner checks JPEG coefficients, sample bits, PNG chunks and JPEG comments. It records multipart JPEG boundaries when the part length agrees with the carved frame. Use `--native-only` to skip external tools.

Release archives include the visual runtime with all dependencies. Extract the complete archive and run `unpaxer --stego input -o results`. Nix and NUR install the runtime dependencies automatically. The macOS visual bundle requires macOS 15 or newer.

For a source build, install Python 3.10+ with NumPy and Pillow in a virtual environment, Tesseract with English data and fontconfig. Install DejaVu Sans Mono Bold or point `UNPAXER_OCR_FONT` at the font file. To build the bundled visual worker, install `packaging/visual-requirements.txt` and run `python bench/build_visual.py target/visual-runtime`.

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install numpy pillow
python3 -B tests/visual_test.py
cargo run --release --locked -- --stego input -o results
```

The visual worker reads a carrier from stdin and uses Tesseract. Source builds use isolated Python mode. It runs with the caller's permissions. Use an isolated environment for untrusted files. It examines up to 32 carriers per run, 8 MiB per carrier and 4 million pixels per image. It checks spatial RGB bit planes, grayscale text and faint lettering on flat backgrounds. Spectrogram OCR targets horizontal monospace text. Audio analysis uses up to 2 million samples from the first channel of 8-, 16- or 32-bit integer PCM. The native PCM bit scanner also handles 24-bit samples.

Candidate transcripts are saved as text and marked `heuristic` in reports and extraction recipes. Verify them against the source. JPEG recompression can erase original pixel bits, PNG chunks and appended files. Keep the original file when sharing a challenge.

With `--stego`, text carving searches overlapping input windows and derived image/audio bytes for JSON objects and arrays, XML documents, HTTP(S) URLs, structured tokens, and canonical Base64 or hex with recognizable decoded contents. Outputs use the detected extension. Reports include source ranges and derived byte offsets and lengths where available. Content hashes prevent duplicate files.

Text candidates are heuristic. Ordinary readable prefixes remain report hints. Image projections examine up to 1 MiB of derived bytes for text, with at most 16 distinct text outputs per carrier. File carving uses 1 MiB windows with 64 KiB overlap and the existing scan, candidate and time budgets. Encoded strings and embedded documents are bounded to 64 KiB and URLs to 4 KiB. Short structured tokens away from the beginning of a projection require at least 16 characters.

### Replay an LSB recipe

Use `unpaxer --lsb-recipe robot-lsb.json stiker.png -o result` with a PNG or BMP carrier. The recipe can use the `stego` object from an applicable finding. For example, save this as `robot-lsb.json`.

```json
{
  "channels": "B",
  "order": "rows",
  "bit_plane": 0,
  "bits_per_sample": 1,
  "lsb_first": false,
  "skip_bits": 0,
  "derived_offset": 0,
  "derived_length": 25,
  "save_plane": true
}
```

The optional plane export writes one grayscale PNG from a single channel and bit. Its pixels stay in their original positions. The byte range is measured after skipping the initial bits and packing the stream. Omit the range to carve structurally validated files from the selected stream instead. Automatic `--stego` also scans the full generated image and PCM LSB streams for supported binary signatures, subject to the input, scan, candidate and time budgets. The image text scan still uses the first 1 MiB per projection.

### Binwalk observations

Nix and NUR include Binwalk. With [Binwalk 3](https://github.com/ReFirmLabs/binwalk) on PATH, use `unpaxer --binwalk input -o result` or `unpaxer-bridge plan -binwalk input`. A selected LSB recipe also sends its derived stream to Binwalk. UNpaXer runs Binwalk in signature mode on up to 8 MiB per scan and records observations in `report.json`. The bridge includes them in `binwalk_findings`. Native extraction uses its own format validation and output budgets.
