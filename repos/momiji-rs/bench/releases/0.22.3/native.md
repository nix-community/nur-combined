# Native CLI and compiler timings for sasso 0.22.3

Measured on December 11, 2026 with the published sasso Linux x86-64 GNU binary. Both native Dart Sass releases use their standalone Linux packages. Version 1.104.1 is sasso's compatibility target. The two JavaScript CLI rows use the local npm installation of Sass 1.104.1. [sasso release](https://github.com/momiji-rs/sasso/releases/tag/v0.22.3) · [Dart Sass 1.104.1](https://github.com/sass/dart-sass/releases/tag/1.104.1) · [Dart Sass 1.109.0](https://github.com/sass/dart-sass/releases/tag/1.109.0)

## Results

Each cell gives the median in milliseconds, followed by the 25th and 75th percentiles. One rule, cold large and cold handwritten each start a new compiler process. Batch measures total time to produce 40 outputs. Warm large measures one compile inside a running process. [Per-round samples](native/samples.csv) · [Table calculation](native/table.py)

| Engine | One rule | Cold large | Cold handwritten | Batch of 40 | Warm large |
| --- | ---: | ---: | ---: | ---: | ---: |
| sasso 0.22.3 | 1.13 (1.11–1.24) | 7.99 (7.80–8.16) | 1.61 (1.54–1.67) | 39.19 (39.11–39.59) | 5.69 (5.68–5.72) |
| Grass 0.13.4 | 0.71 (0.70–0.79) | 21.60 (21.39–21.76) | 1.38 (1.28–1.44) | 96.50 (96.04–96.69) | 15.44 (15.38–15.55) |
| Dart Sass native 1.104.1 | 5.12 (4.79–5.33) | 70.03 (69.08–71.05) | 6.71 (6.36–6.98) | 578.25 (557.37–582.24) | — |
| Dart Sass native 1.109.0 | 5.64 (5.55–5.69) | 73.35 (72.46–74.35) | 7.44 (7.22–7.54) | 600.98 (590.95–614.80) | — |
| npm Sass 1.104.1 | 140.34 (138.87–141.21) | 748.34 (745.12–750.68) | 172.33 (170.96–173.76) | 1506.24 (1492.46–1511.57) | — |
| npx Sass 1.104.1, offline | 280.75 (279.32–283.89) | 887.90 (885.87–892.93) | 312.41 (311.12–314.44) | 1640.02 (1624.82–1654.15) | — |

On the generated large input, a fresh sasso process was 2.70× faster than the Grass CLI and 8.76× faster than the pinned native Dart Sass CLI. The one-worker batch took 39.19 ms for sasso and 96.50 ms for the Grass adapter. Inside a warm process sasso took 5.69 ms per large compile, a 2.72× advantage over Grass. The Grass CLI finished first on the one-rule and handwritten inputs. A fresh `/usr/bin/true` invocation through the same timer took 0.47 ms (0.28–0.52).

The first three Grass timings use its public CLI built with `cargo install --locked grass --version 0.13.4`. That CLI accepts one input and one destination. Its batch and warm timings use a small release-mode Rust executable that calls the Grass 0.13.4 library, writes one CSS file per input for the batch, and measures the in-memory compile loop. The standalone Dart and npm CLIs have no comparable loop option. [Grass adapter](native/grass-harness/src/main.rs)

## Inputs and output checks

All compilers used expanded CSS, with warnings and source maps disabled where supported. The single-file CLIs sent CSS to stdout, which the harness redirected to `/dev/null` during timed runs. It captured stdout separately for the byte checks. For each batch measurement the harness passed 40 explicit entries to one process and created 40 CSS files in a fresh, empty tmpfs directory. Creating the directory, reading and hashing outputs, and cleaning up all happened outside the timer. Sasso used `--jobs 1`. [Benchmark runner](native/run.py)

| Input | SCSS bytes | CSS bytes, sasso and Dart Sass | CSS bytes, Grass |
| --- | ---: | ---: | ---: |
| One rule, `.a{b:c}` plus a newline | 8 | 15 | 15 |
| [400 generated components](../../corpus/generated/large.scss) | 9,303 | 521,029 | 442,254 |
| [Handwritten entry with imports](../../corpus/handwritten/main.scss) | 3,688 across the entry and two partials | 6,859 | 5,065 |
| [40 batch entries](../../corpus/batch) | 88,080 total | 3,094,840 | 2,617,120 |

Sasso matched both native Dart Sass versions and both npm invocations byte-for-byte on all 43 inputs, including the CLI newline. The generated large output has 25,999 lines and SHA-256 `05ab2c8ff5a910d9f0cb5430674c80995879e85cd523eebf04a457f96595e1c8`. Every timed batch also matched its engine's reference per-filename digest. Grass produced fewer bytes on 42 inputs. For example, it serializes generated colors as hexadecimal where Dart Sass emits fractional RGB percentages. Even after the repository's 8-bit color and whitespace normalization, 50 of the generated large stylesheet's 25,200 normalized lines differ. The Grass adapter and its public CLI produced identical bytes for each of the three single-entry cases. [Output fingerprints](native/outputs.json) · [Color and whitespace comparison](../../scripts/canon_css.py)

## Timing and reproduction

The Linux host used an AMD Ryzen AI MAX+ 395 with 16 physical cores, 32 hardware threads and 125 GiB RAM, running kernel 7.2.15-1-omarchy. The benchmark process and all children shared logical CPU 4, with the frequency governor set to `performance`. Inputs, binaries and output directories were on tmpfs with a warm filesystem cache. Cold timings therefore measure process launch, compiler work and output delivery. The single-core restriction also applies to background threads in Node and Dart.

The runner rotated the first engine and workload each round. Three warmup rounds preceded the 15 reported rounds. In the CSV, rounds −3 to −1 contain warmup measurements excluded from the statistics. The warm loop reads the source once, makes one unmeasured compile, then measures 32 complete compilations including CSS serialization. Sasso's own `--loop` reports its per-compile time. The Grass adapter uses `from_string`, whose API accepts an owned string and copies the borrowed input on each call. The other cells use elapsed time from just before process launch to exit. npm fetched the pinned package only during setup. All measured `npx --offline sass` invocations found that local package.

The host used Rust 1.99.1 with LLVM 23.1.1 for Grass, Python 3.14.8, Node 22.23.4 and npm 10.9.9. Sasso's release archive SHA-256 is `3bac67bf5e2a0937de59b57296847be6719fc65b41e6d8919753631113923d96`. The setup script verifies all three release archives. From the repository root on x86-64 Linux, choose an available logical CPU and an empty work directory.

```sh
runner=bench/releases/0.22.3/native
work=$(mktemp -d)
bash "$runner/prepare.sh" "$work"
python3 "$runner/run.py" "$work" --cpu 4 --runs 15 --warmups 3 --loops 32
python3 "$runner/table.py" "$work/native-samples.csv"
```

## Where the one-rule CLI spends time

With only the one-rule input and the three native CLI commands rotating on CPU 6, sasso's median fell from **0.630 ms** to **0.432 ms** with `--jobs 1`. Grass took **0.390 ms** in the same run. Every command wrote identical CSS. This subset keeps executables and filesystem data hot across successive launches. The table above interleaves larger workloads and measures a different startup condition. [48 timing rounds and 12 counter rounds](native/startup.csv)

An explicit worker count skips the Linux default's CPU topology lookup, which reads `/proc/cpuinfo`. A single-entry compile uses the serial path for either setting. The release retired a median 859,091 user-space instructions with automatic worker detection and 452,969 with `--jobs 1`. Deferring topology detection for single-entry CLI compiles is one concrete opportunity to close the cold-start gap. [CLI implementation at v0.22.3](https://github.com/momiji-rs/sasso/blob/v0.22.3/src/main.rs#L1485)

To repeat the comparison, compile `.a{b:c}` followed by a newline with the flags below. The wall-time driver shuffled the three commands in each round after three warmups, spawning a fresh process directly and discarding stdout. In separate invocations, `perf stat -e instructions:u,minor-faults` collected the counters.

```sh
taskset -c 6 "$SASSO_BIN" --quiet --no-source-map tiny.scss
taskset -c 6 "$SASSO_BIN" --quiet --no-source-map --jobs 1 tiny.scss
taskset -c 6 "$GRASS_BIN" --quiet tiny.scss
```
