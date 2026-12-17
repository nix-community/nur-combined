# Native CLI and compiler timings for sasso 0.23.2

The Linux x86-64 GNU [release binary](https://github.com/momiji-rs/sasso/releases/tag/v0.23.2) ran on an AMD Ryzen AI MAX+ 395 on December 15, 2026. Each cell gives the median in milliseconds followed by the 25th and 75th percentiles across 15 interleaved rounds. The first three rounds in the [CSV](native.csv), numbered −3 through −1, warm the cache and are excluded.

| Engine | One rule | Cold large | Cold handwritten | Batch of 40 | Warm large |
| --- | ---: | ---: | ---: | ---: | ---: |
| sasso 0.23.2 | 0.75 (0.69–0.84) | 7.77 (7.40–8.06) | 1.33 (1.26–1.40) | 39.15 (38.93–39.40) | 5.80 (5.76–5.90) |
| Grass 0.13.4 | 0.68 (0.65–0.76) | 22.65 (21.71–24.91) | 1.27 (1.26–1.35) | 98.47 (97.86–98.97) | 16.63 (16.00–18.21) |
| Dart Sass native 1.104.1 | 5.25 (5.06–5.44) | 72.26 (71.83–79.08) | 6.87 (6.80–7.00) | 630.90 (607.71–646.92) | — |
| Dart Sass native 1.109.0 | 5.60 (5.50–5.88) | 77.48 (74.80–83.76) | 7.41 (7.22–7.56) | 673.87 (647.25–698.39) | — |
| npm Sass 1.104.1 | 150.14 (145.29–156.89) | 814.74 (793.53–831.05) | 190.53 (178.92–194.26) | 1676.13 (1649.15–1802.63) | — |
| npx Sass 1.104.1, offline | 299.03 (288.15–313.53) | 955.88 (941.31–982.17) | 341.03 (328.42–350.69) | 1822.52 (1763.05–1887.03) | — |

Grass had the lowest median on the two smallest inputs. The interquartile ranges overlapped in both cases. Sasso finished first in 5 of 15 rounds for a single rule and 7 of 15 for the handwritten stylesheet. The [startup experiment](../../startup_2026-12-15.md) shows how the mix of workloads affects these small differences. Sasso had the lowest median for the large input and the batch. Starting `/usr/bin/true` through the same timer took a median of 0.52 ms.

## Inputs and outputs

The [runner](../0.22.3/native/run.py) starts a fresh process for each one-rule, [generated](../../corpus/generated/large.scss), [handwritten](../../corpus/handwritten/main.scss) and [40-file](../../corpus/batch) measurement. Single files go to stdout redirected to `/dev/null`. Each batch writes to a fresh tmpfs directory, with one sasso worker. CSS is expanded and source maps are off. Directory creation and hashing are outside the timer. All 43 sasso outputs matched the two native Dart releases and both npm invocations byte-for-byte. The 9,303-byte generated input produced 521,029 bytes with the CLI newline. [Output fingerprints](outputs.json)

The [Grass adapter](../0.22.3/native/grass-harness/src/main.rs) runs its 0.13.4 library for the batch and warm tests. The other Grass rows use the official CLI. For the warm measurement each Rust engine reads the large input once, compiles once to warm up and times 32 compilations including serialization. Grass copies the source for its owned-string API. The Dart CLI has no equivalent loop.

## Reproduction

The benchmark used CPU 4 on Linux 7.2.15 with the performance governor and a warm filesystem cache. The [framework runs](frameworks.md) used different cores. Node was 22.23.4, npm 10.9.9 and Python 3.14.8. The npm Sass CLI was installed locally before timing. Every npx invocation ran offline.

The [previous setup script](../0.22.3/native/prepare.sh) pins both standalone Dart archives, Grass and npm Sass. The corpus is unchanged. The commands below reuse that setup, extract the 0.23.2 CLI into the work directory and update the runner's version check. The release archive SHA-256 matches the published checksum.

```sh
runner=bench/releases/0.22.3/native
work=$(mktemp -d)
bash "$runner/prepare.sh" "$work"
file=sasso-x86_64-unknown-linux-gnu.tar.xz
curl -fsSL "https://github.com/momiji-rs/sasso/releases/download/v0.23.2/$file" -o "$work/$file"
echo "4503ac24f5b8ce38d999d78ac9e8de26dadb76c14074ba9b6ba15fb58fc7350d  $work/$file" | sha256sum -c -
tar xf "$work/$file" -C "$work"
sed 's/sasso 0.22.3/sasso 0.23.2/' "$runner/run.py" > "$work/run.py"
python3 "$work/run.py" "$work" --cpu 4 --runs 15 --warmups 3 --loops 32
sed 's/sasso 0.22.3/sasso 0.23.2/' "$runner/table.py" | python3 - "$work/native-samples.csv"
```

## Rust library

We also built the [0.23.2 tag](https://github.com/momiji-rs/sasso/tree/v0.23.2) with Rust 1.99.1 on the same host. Each column shows the median of 30 samples on CPU 8. We ran both suites twice before the final CLI measurements. Each sample times one call to `sasso::compile` on an in-memory string. The CLI warm loop above also prepares file-specific options for each call.

| Input | Default, run 1 | Default, run 2 | ScopedAlloc, run 1 | ScopedAlloc, run 2 |
|---|---:|---:|---:|---:|
| `childless_at_rules` | 1.647 ms | 1.652 ms | — | — |
| `include_content` | 836.9 µs | 838.3 µs | — | — |
| `large_expanded` | 6.717 ms | 6.746 ms | 6.038 ms | 6.061 ms |
| `large_map_literal_with_url_silent` | 339.4 µs | 345.2 µs | 294.2 µs | 293.5 µs |

The first two [default allocator benchmarks](../../../benches/library.rs) exercise a loop emitting 16,000 childless at-rules and a stylesheet with 1,024 separate `@include` content blocks, respectively. The last two cases use the same source, options and warning policy in the [ScopedAlloc suite](../../../benches/compile.rs). The large map case includes a source URL and a silent warning handler.

```sh
taskset -c 8 cargo bench --locked --bench library -- --sample-count 30
taskset -c 8 cargo bench --locked --bench compile -- large_expanded large_map_literal_with_url_silent --sample-count 30
```
