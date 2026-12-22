# Prince NixOS Flake Configuration

[![NixOS](https://img.shields.io/badge/NixOS-5277C3?logo=nixos&logoColor=white)](https://nixos.org)
[![Prince](https://img.shields.io/badge/Prince-17-orange)](https://www.princexml.com/)

A NixOS package for **Prince** — a tool that converts HTML documents to PDF using
CSS. This package wraps the official generic Linux binary with automatic library
path configuration via `autoPatchelfHook`.

**Platforms:** `x86_64-linux`, `aarch64-linux`

---

## Installation

The package is published through [NUR](https://github.com/nix-community/NUR)
as `nur.repos.ahmet-cetinkaya.prince-bin`. With the NUR overlay enabled:

```nix
{ pkgs, ... }: {
  environment.systemPackages = [ pkgs.nur.repos.ahmet-cetinkaya.prince-bin ];
}
```

---

## Usage

Convert an HTML document to PDF:

```bash
prince input.html -o output.pdf
```

See the [Prince documentation](https://www.princexml.com/doc/) for CSS support
and command-line options.

---

## Updating

An update script is provided to automatically fetch the latest release:

```bash
./update.sh
```

The script:
1. Resolves the latest Prince version from [princexml.com](https://www.princexml.com/)
2. Prefetches the x86_64 and aarch64 tarballs into the Nix store and takes their SRI hashes
3. Writes the new version and hashes to `sources.json`

Versions and checksums are validated before they are written.

---

## Runtime Dependencies

The package bundles and patches the following runtime libraries:

| Library      | Purpose                          |
|--------------|----------------------------------|
| `fontconfig` | Font rendering                   |
| `libidn`     | Internationalized domain names   |
| `libxml2`    | XML parsing                      |
| `zlib`       | Compression                      |
| `cacert`     | CA certificate bundle (TLS)      |

---

## Package Structure

```text
prince-bin/
├── default.nix       # Nix derivation (sources, build inputs, install phase)
├── sources.json      # Pinned version and hashes, written by update.sh
├── update.sh         # Script to fetch latest release and update hashes
└── README.md
```

---

## License

Prince is proprietary software; it is free for non-commercial use and adds a
watermark to output unless licensed. See the
[Prince licensing page](https://www.princexml.com/purchase/) for details.
