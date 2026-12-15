# Native CLI and compiler timings for sasso 0.23.1

The Linux x86-64 GNU [release binary](https://github.com/momiji-rs/sasso/releases/tag/v0.23.1) ran on an AMD Ryzen AI MAX+ 395 on December 15, 2026. Each cell gives the median in milliseconds followed by the 25th and 75th percentiles across 15 interleaved rounds. The first three rounds in the [CSV](native.csv), numbered −3 through −1, warm the cache and are excluded.

| Engine | One rule | Cold large | Cold handwritten | Batch of 40 | Warm large |
| --- | ---: | ---: | ---: | ---: | ---: |
| sasso 0.23.1 | 0.81 (0.78–0.88) | 8.00 (7.85–8.19) | 1.36 (1.32–1.47) | 40.37 (40.22–40.66) | 5.96 (5.92–6.06) |
| Grass 0.13.4 | 0.69 (0.64–0.76) | 23.41 (22.53–24.80) | 1.30 (1.24–1.39) | 98.79 (98.21–99.42) | 16.33 (16.08–18.75) |
| Dart Sass native 1.104.1 | 5.53 (4.80–5.61) | 76.96 (71.16–80.17) | 7.10 (6.91–7.25) | 622.55 (610.52–651.45) | — |
| Dart Sass native 1.109.0 | 5.75 (5.56–5.86) | 78.78 (75.84–85.64) | 7.45 (7.25–7.66) | 674.52 (655.77–695.86) | — |
| npm Sass 1.104.1 | 147.85 (145.78–158.05) | 820.00 (792.86–829.48) | 191.88 (182.32–195.61) | 1699.02 (1655.20–1806.21) | — |
| npx Sass 1.104.1, offline | 302.77 (294.60–314.08) | 953.64 (943.78–984.39) | 345.39 (334.44–353.21) | 1816.30 (1782.12–1958.16) | — |

Grass had the lowest median for the two small inputs. The handwritten timings overlap across their middle quartiles. Sasso had the lowest median for the large input and the batch. Starting `/usr/bin/true` through the same timer took a median of 0.51 ms.

## Inputs and outputs

The [runner](../0.22.3/native/run.py) starts a fresh process for each one-rule, [generated](../../corpus/generated/large.scss), [handwritten](../../corpus/handwritten/main.scss) and [40-file](../../corpus/batch) measurement. Single files go to stdout redirected to `/dev/null`. Each batch writes to a fresh tmpfs directory, with one sasso worker. CSS is expanded and source maps are off. Directory creation and hashing are outside the timer. All 43 sasso outputs matched the two native Dart releases and both npm invocations byte-for-byte. The 9,303-byte generated input produced 521,029 bytes with the CLI newline. [Output fingerprints](outputs.json)

The [Grass adapter](../0.22.3/native/grass-harness/src/main.rs) runs its 0.13.4 library for the batch and warm tests. The other Grass rows use the official CLI. For the warm measurement each Rust engine reads the large input once, compiles once to warm up and times 32 compilations including serialization. Grass copies the source for its owned-string API. The Dart CLI has no equivalent loop.

## Reproduction

The benchmark used CPU 4 on Linux 7.2.15 with the performance governor and a warm filesystem cache. The [framework runs](frameworks.md) used different cores. Node was 22.23.4, npm 10.9.9 and Python 3.14.8. The npm Sass CLI was installed locally before timing. Every npx invocation ran offline.

The [previous setup script](../0.22.3/native/prepare.sh) pins both standalone Dart archives, Grass and npm Sass. The corpus is unchanged. The commands below reuse that setup, extract the 0.23.1 CLI into the work directory and update the runner's version check. The release archive SHA-256 matches the published checksum.

```sh
runner=bench/releases/0.22.3/native
work=$(mktemp -d)
bash "$runner/prepare.sh" "$work"
file=sasso-x86_64-unknown-linux-gnu.tar.xz
curl -fsSL "https://github.com/momiji-rs/sasso/releases/download/v0.23.1/$file" -o "$work/$file"
echo "618f64e119be0fc5410af51b58ae22acd26f424d76b83a26edb909ef092a816c  $work/$file" | sha256sum -c -
tar xf "$work/$file" -C "$work"
sed 's/sasso 0.22.3/sasso 0.23.1/' "$runner/run.py" > "$work/run.py"
python3 "$work/run.py" "$work" --cpu 4 --runs 15 --warmups 3 --loops 32
sed 's/sasso 0.22.3/sasso 0.23.1/' "$runner/table.py" | python3 - "$work/native-samples.csv"
```
