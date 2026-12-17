# sasso

[![crates.io](https://img.shields.io/crates/v/sasso.svg)](https://crates.io/crates/sasso)
[![docs.rs](https://img.shields.io/docsrs/sasso)](https://docs.rs/sasso)
[![CI](https://github.com/momiji-rs/sasso/actions/workflows/ci.yml/badge.svg)](https://github.com/momiji-rs/sasso/actions/workflows/ci.yml)
[![CodSpeed](https://img.shields.io/endpoint?url=https://codspeed.io/badge.json)](https://app.codspeed.io/momiji-rs/sasso?utm_source=badge)
[![sass-spec](https://img.shields.io/badge/sass--spec-99.0%25_of_attempted-brightgreen)](#conformance)
[![dart-sass](https://img.shields.io/badge/dart--sass-1.104.1_parity-blue)](#conformance)
[![runtime deps](https://img.shields.io/badge/runtime_deps-0-brightgreen)](Cargo.toml)
[![license](https://img.shields.io/crates/l/sasso.svg)](#license)

A pure-Rust **SCSS → CSS compiler** — a from-scratch dart-sass alternative.
Zero runtime dependencies, wasm-friendly, usable as a **library** and a
**CLI**, and designed to match **dart-sass 1.104.1** byte-for-byte on the
subset it implements.

> Status: v0.x, maturing fast. Compiles real-world SCSS and indented `.sass`
> byte-identically to **dart-sass 1.104.1** — on a 148-entry-point production
> corpus, 147/148 files match byte-for-byte in *both* output styles and
> 148/148 source maps match exactly — and **passes 99.0% of the official
> [sass-spec](https://github.com/sass/sass-spec) suite (14,114 / 14,258
> attempted)**, tracked as a ratchet (see [Conformance](#conformance) for what
> that denominator means). Every divergence we know about is listed in
> [docs/dart-sass-divergences.md](docs/dart-sass-divergences.md).
>
> On the dependency-free Lichess checkout used for the 0.23.2 benchmarks,
> both compilers built 138 of the 148 entries. Of those, 137 matched in each
> output style and all 138 external source maps matched. The differing entry
> was `ui/learn/css/build/learn.scss`.
> [Lichess inputs and output checks](bench/releases/0.23.2/bindings.md)

## Why another Sass compiler?

`grass` targets dart-sass 1.54.3. Later Sass releases changed color
serialization and introduced functions such as `color.channel`, which the
Bulma revision in our benchmark uses. `sasso` targets dart-sass **1.104.1**
with a span-first parser, a modern color model and a zero-dependency,
sandbox-friendly core.¹ [Framework comparison](bench/releases/0.23.2/frameworks.md)
· [Grass compatibility analysis](docs/GRASS_LANDSCAPE.md)

¹ Exactly one dependency exists, only on Windows, and only for the CLI's
`--update`/`--watch` timestamp: `std` exposes no local time on any platform,
and Windows has no tz database to read. A POSIX, wasm or wasip1 build still
resolves to nothing at all. See `Cargo.toml` for why a safe-API crate beats a
second `unsafe` exemption here.

## Features (this slice)

- `$variables`, lexical scoping, `!default`, `!global`
- Nesting, the `&` parent selector (with selector-list multiplication), and
  combinator normalization (`>`, `+`, `~`)
- `#{}` interpolation in selectors, property names and values
- `//` (stripped) and `/* */` (preserved) comments
- Numbers with units and unit arithmetic (`$pad * 2 → 16px`)
- A full color model with fractional channels + author-spelling preservation
  (`red`, `#336699`, `rgb()`/`hsl()` round-trip unchanged)
- Color functions: `rgb`/`rgba`/`hsl`/`hsla`/`mix`/`lighten`/`darken`/
  `percentage` (+ `red`/`green`/`blue`/`alpha`)
- `@import` partial inlining through a pluggable [`Importer`] (CSS imports
  pass through)
- `expanded` and `compressed` output styles
- **Source maps (v3)** — byte-exact to dart-sass 1.104.1, on the library
  (`compile_with_source_map`), the CLI (on by default when writing a file,
  like dart-sass; `--embed-source-map` inlines one), and wasm
  (`compile(scss, { sourceMap: true })`)
- Verbatim preservation of CSS functions it doesn't own (`calc`, `var`,
  `clamp`, `translateX`, …)

Since this slice was written the ratchet has added a great deal more —
`@mixin`/`@function`, control flow (`@if`/`@each`/`@for`/`@while`), `@extend`
and `%placeholder`s, a `calc()` engine, the CSS unit system + math functions,
full CSS Color 4 color spaces (`oklch`/`lab`/`color()`…), structured
`@media`/`@supports`, maps, the `@use`/`@forward` module system (built-in
`sass:*` modules + user files), and the indented `.sass` syntax. **The
compiler passes 99.0% of the attempted sass-spec suite (14,114 / 14,258)**
byte-for-byte against dart-sass 1.104.1 — 11,622 byte-exact CSS outputs plus
2,492 error specs it correctly rejects (see [Conformance](#conformance)), and
every known difference is written down in
[docs/dart-sass-divergences.md](docs/dart-sass-divergences.md).

## Install

**CLI — prebuilt binaries.** Every release ships static binaries for Linux
(gnu + musl), macOS and Windows (x86_64 / aarch64), built with
[cargo-dist](https://github.com/axodotdev/cargo-dist). Grab one from the
[Releases](https://github.com/momiji-rs/sasso/releases) page, or:

```console
$ curl -fsSL https://github.com/momiji-rs/sasso/releases/latest/download/sasso-installer.sh | sh   # Linux/macOS
$ cargo binstall sasso        # fetch the prebuilt binary
$ cargo install sasso         # build from source (needs a Rust toolchain)
```

**CLI — Homebrew.** macOS and Linux, arm64 and x86_64. It installs the same
prebuilt binary as above, from
[momiji-rs/homebrew-tap](https://github.com/momiji-rs/homebrew-tap):

```console
$ brew trust --formula momiji-rs/tap/sasso
$ brew install momiji-rs/tap/sasso
```

`brew trust --formula` grants the narrowest trust there is — this formula, not
the tap — and is what lets `brew info sasso` and `brew upgrade sasso` work by
short name afterwards.

**CLI — Nix.** This repo is a flake, so nothing has to be packaged first:

```console
$ nix run github:momiji-rs/sasso -- --version
$ nix profile install github:momiji-rs/sasso
```

In a NixOS or nix-darwin configuration, add the flake's `overlays.default` and
`pkgs.sasso` resolves to it — alongside `pkgs.sasso-ffi`, the C ABI packaged for
building against (`libsasso`, `sasso.h`, a pkg-config file). `nix develop` drops
you into the toolchain CI uses, dart-sass included, so the opt-in parity suite
runs offline (`SASSO_PARITY=1 cargo test --test parity`).

A configuration that already uses the
[Nix User Repository](https://github.com/nix-community/NUR) can name the
package instead of the flake — `pkgs.nur.repos.momiji-rs.sasso`, and
`sasso-ffi` beside it. It trails `master`: NUR normally re-locks daily, and
keeps the last revision that evaluated if a newer one does not. See
[`nix/README.md`](nix/README.md) for the packaging itself.

**Library — crates.io.**

```console
$ cargo add sasso
```

**npm.** Mirrors the dart-sass *modern* JS API, so it is a drop-in for the
`sass` package in build tools (no wasm-bindgen, no build step):

```console
$ npm install sasso
```

One install, two engines. The package carries the wasm build — which works
everywhere, including the browser — and pulls a **native addon**
(`sasso-native-<platform>`) as an `optionalDependency` on macOS and Linux. The
output is byte-identical either way.

**The `sasso` command** prefers the addon when it is there and falls back to
wasm when it is not; `SASSO_ENGINE=wasm|native` forces a choice, and
`sasso --engine` prints which one an install actually runs (a fallback on a
platform that has a prebuilt addon also says so on stderr). If a `sasso` **binary** is on `PATH` and
its version matches the package **exactly**, the command line is handed to it
and the run ends with its exit code — so `brew install momiji-rs/tap/sasso`
speeds up the `npx sasso` in a project's scripts without touching them
(momiji-rs/sasso#24). The version has to match because a package pinned in
`devDependencies` must not silently compile with whatever sasso a developer
happens to have; a mismatch is passed over in silence. The version is read
from a marker in the binary's file before anything is run, so a mismatched
`sasso` on `PATH`, such as an older Homebrew one, costs a file read instead of a
process start. `SASSO_BINARY=<path>`
names a binary explicitly, version unchecked, and `SASSO_BINARY=0` turns the
hand-off off. `SASSO_DEBUG_ENGINE=1` prints which of these happened and why.
`--watch` stays in-process. The npm CLI combines Node filesystem events with
a polling sweep. The native binary polls. On Linux x86-64, the median time
from an atomic save to updated CSS was **1.3 ms** for the 0.23.2 npm CLI
using the native addon, **28.2 ms** for the direct binary and **27.1 ms** for
native Dart Sass 1.104.1. Each figure covers twelve fresh watchers with
the save spread across the polling interval. `--update` delegates to a
version-matched binary.
[Watch measurements and event delivery](bench/releases/0.23.2/bindings.md)

**Importing the library** uses size-optimized Wasm for `sasso`, speed-optimized
Wasm for `sasso/speed`, and the native addon for `sasso/native`. On Lichess's
138 dependency-free entries, the following medians include process startup
and compressed CSS writes. Sasso 0.23.2 used four workers on four physical
cores. Dart Sass ran with the same CPU allocation.
[CLI flags, one-worker results and parity](bench/releases/0.23.2/bindings.md)

| CLI, Linux x86-64 | Time for 138 entries |
|---|---:|
| sasso release binary | **134.9 ms** |
| Installed npm CLI handing off to that binary | 159.4 ms |
| Installed npm CLI using the native addon | 171.8 ms |
| Installed npm CLI using speed Wasm | 659.7 ms |
| Native Dart Sass 1.104.1 | 771.8 ms |

On a shorter 40-file compressed batch, the native addon took 37.7 ms, native
Dart Sass took 198.6 ms, and speed Wasm took 296.9 ms. With one worker the
same Wasm batch took 239.2 ms. [Batch measurements](bench/releases/0.23.2/bindings.md)

**Spawning the compiler from a tool.** You may not need to install the binary
separately: the platform package that brings the addon also carries the
release's `sasso` binary, byte-identical to the one on the Releases page, and
`"sasso/binary"` returns its path. A tool that spawns the compiler once per
change, as a build watcher does, can skip node entirely:

```js
import { spawnSync } from "node:child_process";
import { binaryPath } from "sasso/binary";

// null where there is no prebuild (Windows, musl) or optional deps were skipped
const sasso = binaryPath() ?? "node_modules/.bin/sasso";
spawnSync(sasso, ["src/app.scss:dist/app.css"], { stdio: "inherit" });
```

For one Lichess entry point with `--embed-sources`, the direct binary took
**3.3 ms** on Linux x86-64. The installed npm CLI handing off to the same
binary took **24.9 ms** and the native Dart Sass CLI took **14.4 ms**.
[Source-map and timing checks](bench/releases/0.23.2/bindings.md)

A shell script can also resolve the bundled executable:

```console
$ node --input-type=module -e 'import("sasso/binary").then((m) => console.log(m.binaryPath()))'
```

Nothing switches over by itself. `node_modules/.bin/sasso` stays the node
CLI, because an install script is the only way to repoint it, and npm 12,
pnpm 12 and yarn 4 all skip dependency install scripts by default (pnpm 12
fails the install over an unapproved one). `binaryPath()` throws, as
`"sasso/native"` does, if the platform package carries a binary but is not the
same version as `sasso`.

```js
import { compileString } from "sasso";
compileString("a { color: #ffffff }", { style: "compressed" }).css; // a{color:#fff}
```

Works as the `sass` implementation in **webpack/sass-loader** (`implementation:
require("sasso"), api: "modern"`) and **Vite** (alias `"sass": "npm:sasso"`).

## Library usage

```rust
use sasso::{compile, Options, OutputStyle};

let scss = "$c: #336699; .a { color: $c; &:hover { color: lighten($c, 10%); } }";
let css = compile(scss, &Options::default()).unwrap();
assert!(css.contains("a:hover"));

// Minified:
let min = compile(scss, &Options::default().with_style(OutputStyle::Compressed)).unwrap();
```

`@import` resolution is controlled by an [`Importer`] you supply, so file
access stays on your side of any sandbox:

```rust
use sasso::{compile, Importer, Options};

struct MyFs;
impl Importer for MyFs {
    fn resolve(&self, path: &str) -> Option<String> {
        std::fs::read_to_string(format!("scss/_{path}.scss")).ok()
    }
}
let css = compile("@import \"base\";", &Options::default().with_importer(&MyFs)).unwrap();
```

A ready-made [`FsImporter`] is provided for standalone/CLI use.

### Compile at build time

With the `macro` feature, `sasso::include!` compiles a stylesheet while your
crate builds and expands to the CSS as a `&'static str` — no `build.rs`, and
the compiler stays out of your binary:

```toml
[dependencies]
sasso = { version = "0.23", default-features = false, features = ["macro"] }
```

```rust
static CSS: &str = sasso::include!("static/main.scss");

// Options follow the path:
static MIN: &str = sasso::include!(
    "static/main.scss",
    style = "compressed",
    load_paths = ["node_modules"],
);
```

Paths are relative to your crate's root (`CARGO_MANIFEST_DIR`), and the syntax
follows the file's extension. A Sass error fails the build with the same
diagnostic the CLI prints, and every file the stylesheet loads is tracked, so
editing a partial rebuilds the crate. Like the rest of sasso, the macro has no
dependencies of its own — no `syn`, no `quote`.

## CLI usage

The CLI takes the same arguments as `sass`, so a build script written for
dart-sass runs unchanged:

```console
$ cargo install --path .              # installs the `sasso` binary
$ sasso input.scss                    # CSS to stdout (expanded)
$ sasso input.scss out.css            # to a file, with out.css.map (dart's default)
$ sasso --style=compressed --no-source-map input.scss out.css
$ sasso a.scss:out/a.css b.scss:out/b.css   # many files, compiled in parallel
$ sasso scss/:css/                    # a whole tree (partials skipped)
$ sasso -I scss/ main.scss            # add @use/@import load paths
$ echo '.a{color:red}' | sasso --stdin
```

Several inputs (`in:out` pairs or a directory pair) compile in parallel, one
worker per physical core where the topology is known — Linux, via
`/proc/cpuinfo` — and one per CPU where it is not. That is an upper bound: an
affinity mask or a cgroup CPU quota lowers it, and `-j N` overrides it
outright. Diagnostics are reported in command-line order. Supported dart-sass
flags: `--[no-]source-map`, `--source-map-urls`, `--[no-]embed-sources`,
`--[no-]embed-source-map`, `--[no-]error-css`, `--[no-]charset`, `-q/--quiet`,
`--quiet-deps`, `--stop-on-error`, `--[no-]unicode`, `--[no-]color` (accepted;
sasso never colors), `--indented`, `--stdin`. Exit codes match on both CLIs (64
usage, 65 compile error, 66 unreadable input or unwritable output; the worse
of the two when one batch has both). Not supported by the binary:
`--pkg-importer` and the deprecation-selection flags. `--update` and
`-w/--watch` are on both CLIs (#86): `--update` compares the output against
the entry *and* every stylesheet the entry loads, as dart-sass does, and
`--watch` follows that same set, refuses the same three shapes dart refuses,
and prints the same banner and per-write line. `--[no-]poll` selects how the npm CLI
watches — `--poll` sweeps only, `--no-poll` uses node's `fs.watch` only, and
the default is both (#164). On the binary it is still accepted and still does
nothing, because that one always polls: a native watcher would mean a
dependency. `src/watch.rs` and `wasm/npm/_poller.mjs` have the measurements.
`sasso --help` lists everything.

## Conformance

The official sass-spec suite is the parity oracle. The harness in
[`spec/`](spec/) runs the compiler against every spec case and reports a
pass rate; we ratchet it upward over time.

| Metric | Value |
| --- | --- |
| sass-spec commit | `b39c3276` (2026-09-08), reference dart-sass **1.104.1** |
| Total cases | 14,266 |
| Attempted (excl. 8 dart-sass `:todo`) | 14,258 |
| **Passing** | **14,114 — 98.99% of attempted** (98.93% of all 14,266) |
| ↳ byte-exact CSS output | 11,622 |
| ↳ error specs correctly rejected | 2,492 |

*Passing* = byte-exact CSS output match **plus** error specs the compiler
correctly rejects — the standard sass-spec conformance metric (the harness
checks that an error spec errors; the error *message* is tracked separately as
a non-gating metric). The 8 excluded cases are tagged `:todo` for **dart-sass
itself** upstream — dart-sass doesn't pass them either; sasso matches
dart-sass's actual behaviour on all 8 regardless.

The rate is a ratchet, not a high-water mark: CI fails if it drops. It reads
lower than it once did because the pinned suite moved forward — an earlier
snapshot (`1b03109a`, dart-sass 1.101.0, 13,896 attempted) was passed in full,
and re-pinning to a 2026-09-08 suite added cases we do not pass yet. Re-pinning
is deliberate: a conformance number against a stale oracle measures the wrong
thing.

What the remaining cases are, and every other known difference from dart-sass,
is written down in
[docs/dart-sass-divergences.md](docs/dart-sass-divergences.md) — including the
handful that affect compiled output, so the claim above has a checkable
denominator.

**The numbers above are `expanded` output.** sass-spec ships one expectation per
case and dart-sass generated every one of them in the default `expanded` style,
so for most of this project's life no gate looked at compressed CSS at all. A
second ratchet now does, against a committed manifest of per-case digests of
dart-sass 1.104.1's **compressed** output for the same cases
(`spec/COMPRESSED_EXPECT.txt`, see [spec/REPORT.md](spec/REPORT.md)):

| Metric | Value |
| --- | --- |
| **Passing, compressed** | **14,052 — 98.56% of attempted** |
| ↳ byte-exact compressed CSS | 11,560 |
| ↳ error specs correctly rejected (style-independent) | 2,492 |

The gate found 1,528 cases that compile to byte-exact `expanded` CSS and to
compressed CSS that is not byte-exact — every one of them byte-shortening
rather than meaning. Four mechanisms have accounted for 1,422 of them: the
`%`/`deg` a colour function's lightness and hue keep when compressed, which of
dart's two number writers decides whether a fraction loses its leading zero,
which nodes survive compression empty (`@media {}` goes, `@font-face {}` stays
— dart keeps an at-rule it does not know the semantics of), and whether a
preserved call is a calculation or a string (a string carries one spelling for
both styles, so `round(1px, 2bar)` could not lose its space). A fifth, which of
the legacy `rgb()`/`hsl()` forms a colour is written in, accounted for 28 more,
and five smaller ones for the last 14: the order dart multiplies a channel by
its maximum in, the spelling an `@import` keeps for its media modifiers, the
space a plain-CSS `@function`'s SassScript declaration may drop, the escape a
private-use character trades for its own bytes, and what `meta.inspect` escapes
whatever the style. The last one took a sixth: which of dart's node classes an
at-rule came from, which its NAME cannot answer, because the parser decides the
class and `@#{"media"} (a: 1)` is a generic at-rule that merely spells itself
`@media`. The 62 cases that remain are all ones where dart-sass 1.104.1's own
expanded output no longer matches the expectation sass-spec ships, so they
cannot pass both ratchets at once. This is a ratchet like the other one — it can
only go up.

**Strict input validation, too.** Matching dart-sass means rejecting what
dart-sass rejects, not just reproducing its output. sasso errors — rather than
silently accepting — on an invalid hex literal (`#00000`), out-of-grammar
`rgb()`/`hsl()` arguments, a duplicate `@mixin`/`@function` parameter, a
misplaced `@content`/`@extend`, a style rule or declaration inside a
`@function` body, a malformed `:nth-child()` / empty `:not()` selector, a bad
`@charset` or `@at-root (…)` query, and more — each with dart-sass's exact
message.

Run it yourself:

```console
$ spec/fetch.sh                                      # clone the suite
$ cargo build --release
$ SASS_BIN=target/release/sasso python3 spec/run_spec.py
$ python3 spec/check_baseline.py                     # expanded ratchet
$ python3 spec/check_baseline.py --style compressed  # compressed ratchet
```

## Performance

On an AMD Ryzen AI MAX+ 395 running Linux, **sasso 0.23.2 compiled all 20
standalone projects faster than native Dart Sass 1.109.0** in all 480 paired
runs. The ratio of median Dart time to median sasso time was **2.61–13.59×**
for expanded CSS and **2.38–13.65×** for compressed CSS. Each compiler ran
twelve times per project and style on one core with a warm filesystem cache.
Each run started a fresh process and wrote a CSS file.
[All 20 projects, peak memory and samples](bench/releases/0.23.2/frameworks.md)

| Expanded CSS | sasso 0.23.2 | grass 0.13.4 | Dart Sass 1.104.1 | Dart Sass 1.109.0 |
|---|---:|---:|---:|---:|
| Bootstrap | 41.87 ms | 77.11 ms | 141.61 ms | 146.13 ms |
| Bulma | 110.20 ms | compile error | 379.01 ms | 397.34 ms |
| USWDS | 147.73 ms | compile error | 1,975.02 ms | 2,008.43 ms |
| Chirpy | 8.34 ms | 9.13 ms | 22.53 ms | 23.68 ms |

Against the pinned Dart Sass 1.104.1, sasso matched 20/20 expanded and
18/20 compressed outputs byte-for-byte. Bootstrap and Nextcloud differed
only in [license-comment indentation](docs/dart-sass-divergences.md#110-indentation-in-preserved-comments-in-compressed-css).
Grass compiled ten projects and used less peak memory on all ten, with
different CSS bytes on each. On Bulma, sasso used 111.4 MiB against 75.5 MiB
for Dart Sass 1.109.0.

**Grass had the lowest median on the two smallest inputs.** The
interquartile ranges overlapped in both cases. We ran these workloads for
15 interleaved rounds on one core of the same machine.
The generated input contains 9,303 bytes of SCSS and produces 521,029 bytes
of expanded CSS with the sasso and Dart CLIs.
[Quartiles, npm/npx timings and output hashes](bench/releases/0.23.2/native.md)

| Workload (median ms) | sasso | grass | Dart Sass 1.104.1 | Dart Sass 1.109.0 |
|---|---:|---:|---:|---:|
| One rule, fresh CLI | 0.75 | **0.68** | 5.25 | 5.60 |
| Handwritten stylesheet, fresh CLI | 1.33 | **1.27** | 6.87 | 7.41 |
| Generated stylesheet, fresh CLI | **7.77** | 22.65 | 72.26 | 77.48 |
| 40 files, one process, one core | **39.15** | 98.47 | 630.90 | 673.87 |
| Generated stylesheet, warm in-process compile | **5.80** | 16.63 | — | — |

The grass batch and warm rows use its library through a small Rust driver.
The Dart CLI rows include process startup. On the 40-file batch, increasing
sasso from one to 16 workers reduced elapsed time from **38.79 to 5.33 ms**
and raised peak RSS from **7.5 to 40.2 MiB**.
[Worker scaling and samples](bench/releases/0.23.2/frameworks.md#parallel-cli)

The release CLI installs sasso’s scoped bump allocator. The outermost compile
copies out its result and resets the arena. For in-process timings with both
allocators, see the [Rust library benchmarks](bench/releases/0.23.2/native.md#rust-library).
The December audits trace changes in allocation count, peak RSS, and
instruction count through the evaluator and module loader.
[December 10 audit](bench/perf_audit_2026-12-10.md) ·
[December 11 audit](bench/perf_audit_2026-12-11.md) ·
[December 15 audit](bench/perf_audit_2026-12-15.md)

## WebAssembly

Because the library is zero-dependency and pure `std` on every target that
is not Windows — and the one Windows dependency is the CLI's clock, not the
library — it compiles to `wasm32-unknown-unknown` and `wasm32-wasip1` out of
the box (built in CI). The
deployable `.wasm` cdylib ships in two variants, published to npm as
[`sasso`](https://www.npmjs.com/package/sasso):

| npm import | Wasm bytes | gzip bytes | Warm synchronous compile |
|---|---:|---:|---:|
| `sasso` (size) | 1,110,920 | 469,498 | 20.19 ms |
| `sasso/speed` | 2,035,875 | 761,287 | 9.20 ms |

These are the synchronous modules in 0.23.2, measured with gzip level 9.
The same Node 22 benchmark took **6.15 ms** with `sasso/native`, **64.04 ms**
with a reused Sass Embedded compiler, and **111.13 ms** with npm `sass`
1.104.1. Each engine compiled the 9,303-byte source into the same 521,028-byte
CSS string after warmup. The Wasm builds install the scoped bump allocator.
[Cold starts, async modules and sampling method](bench/releases/0.23.2/bindings.md)

## Language bindings

sasso ships as a Rust crate and is usable from other languages too. **First-party**
packages are released by this project and pin a published `sasso` crate version;
**community** bindings are maintained in their own repos.

| Language | Package | Maintained by | How |
| --- | --- | --- | --- |
| **Rust** | [`sasso`](https://crates.io/crates/sasso) (crates.io) | First-party | the core library — see [Library usage](#library-usage) above |
| **JavaScript / wasm** | [`sasso`](https://www.npmjs.com/package/sasso) (npm) | First-party | the in-repo [`wasm/`](wasm/) cdylib — see [WebAssembly](#webassembly) above |
| **Ruby** | [`sasso`](https://rubygems.org/gems/sasso) (RubyGems) | First-party | [`momiji-rs/sasso-ruby`](https://github.com/momiji-rs/sasso-ruby) — an in-process native extension (`magnus` + `rb-sys`) around this crate |
| **Python** | [`sasso`](https://pypi.org/project/sasso/) (PyPI) | First-party | [`momiji-rs/sasso-python`](https://github.com/momiji-rs/sasso-python) — `ctypes` over the C ABI; one prebuilt wheel per platform, no build step |
| **Go** | [`sasso-go`](https://github.com/momiji-rs/sasso-go) (`go get`) | First-party | [`momiji-rs/sasso-go`](https://github.com/momiji-rs/sasso-go) — **pure Go, no cgo**: embeds the [wasm build](#webassembly) and runs it with [`wazero`](https://github.com/tetratelabs/wazero), so `CGO_ENABLED=0` and cross-compilation just work. String-in/CSS-out (for file-based importers use the C ABI via cgo, [below](#from-go)) |
| **PHP** | [`shyim/php-sasso`](https://github.com/shyim/php-sasso) (PIE / pecl) | Community ([@shyim](https://github.com/shyim)) | an [ext-php-rs](https://github.com/davidcole1340/ext-php-rs) extension (`Sasso\Compiler`) wrapping this crate in-process; prebuilt for PHP 8.2–8.5 (Linux glibc/musl, macOS) |

**Ruby framework integrations** build on that gem — drop-in Sass for your stack,
compiled **in-process** (no Node, no Dart, no subprocess) and byte-for-byte
identical to dart-sass:

| Framework | Gem | Repo |
| --- | --- | --- |
| **Rails** (Propshaft + Sprockets) | [`sasso-rails`](https://rubygems.org/gems/sasso-rails) | [`momiji-rs/sasso-rails`](https://github.com/momiji-rs/sasso-rails) |
| **Bridgetown** | [`bridgetown-sasso`](https://rubygems.org/gems/bridgetown-sasso) | [`momiji-rs/bridgetown-sasso`](https://github.com/momiji-rs/bridgetown-sasso) |
| **Hanami** (2.1+) | [`hanami-sasso`](https://rubygems.org/gems/hanami-sasso) | [`momiji-rs/hanami-sasso`](https://github.com/momiji-rs/hanami-sasso) |

These integrations call the Rust compiler from Ruby. The Node measurements above
cover the first-party JS package. [Binding benchmarks](bench/releases/0.23.2/bindings.md)

## C ABI — use sasso from any language

Beyond the packages above, sasso ships a **C ABI** ([`ffi/`](ffi/)) so any
language with a C FFI can drive the compiler in-process. Each
[release](https://github.com/momiji-rs/sasso/releases) attaches a per-target
**`sasso-<version>-<target>-c-api.tar.xz`** (`.zip` on Windows) containing the
prebuilt library and the header — the universal substrate every binding sits on:

```
include/sasso.h
lib/  libsasso.a            # static — link it for a self-contained binary, no runtime dep
      libsasso.so|.dylib    # dynamic (Windows: sasso.dll + sasso.dll.lib + sasso.lib)
```

The ABI is two owned calls plus an optional importer callback — see
[`ffi/include/sasso.h`](ffi/include/sasso.h), the contract notes there, and
runnable bindings for **8 languages** under
[`ffi/examples/`](ffi/examples/) (C, Go, Ruby, Swift, Deno, Bun, LuaJIT, C#).

### From Go

Statically link `libsasso.a` via cgo for a single self-contained binary
(no `CGO_ENABLED=0`, but no runtime dependency either):

```go
package main

/*
#cgo CFLAGS: -I./sasso-c-api/include
#cgo LDFLAGS: ./sasso-c-api/lib/libsasso.a
#include <stdlib.h>
#include "sasso.h"
*/
import "C"
import (
	"fmt"
	"unsafe"
)

func main() {
	src := ".a { .b { color: #336699 } }"
	cs := C.CString(src)
	defer C.free(unsafe.Pointer(cs))
	r := C.sasso_compile(cs, C.size_t(len(src)), nil)
	defer C.sasso_result_free(r)
	if r.ok == 0 {
		panic(C.GoString(r.error))
	}
	fmt.Print(C.GoStringN(r.css, C.int(r.css_len)))
}
```

A fuller cgo binding — options, errors, and a custom importer — is in
[`ffi/examples/go/`](ffi/examples/go/). Prefer no cgo? The first-party
**[`sasso-go`](https://github.com/momiji-rs/sasso-go)** package is ready-made:
`go get` it and it embeds the [wasm build](#webassembly) and runs it with
[`wazero`](https://github.com/tetratelabs/wazero), keeping `CGO_ENABLED=0` and
trivial cross-compilation (string-in/CSS-out; use the cgo path above when you
need file-based importers). Or `dlopen` the dynamic lib at runtime with
[`purego`](https://github.com/ebitengine/purego).

## Testing & coverage

```console
$ cargo test                                  # unit + integration + doctests (offline)
$ SASSO_PARITY=1 cargo test --test parity # live diff vs dart-sass (needs `npx sass`)
$ cargo llvm-cov --workspace                  # coverage report
$ cargo clippy --all-targets -- -D warnings
$ cargo fmt --check
```

## Changelog

Notable changes are recorded in [`CHANGELOG.md`](CHANGELOG.md).

## Code of Conduct

As a Sass implementation, sasso adopts the
[Sass Community Guidelines](https://sass-lang.com/community-guidelines/) — see
[`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).

## License

Licensed under either of [Apache-2.0](LICENSE-APACHE) or [MIT](LICENSE-MIT)
at your option.

[`Importer`]: https://docs.rs/sasso
[`FsImporter`]: https://docs.rs/sasso
