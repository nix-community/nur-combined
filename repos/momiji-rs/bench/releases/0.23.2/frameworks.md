# Framework benchmarks for sasso 0.23.2

On December 15, 2026, the [Linux x86-64 GNU release](https://github.com/momiji-rs/sasso/releases/tag/v0.23.2) compiled all 20 standalone projects. For each project we divided the median native Dart Sass 1.109.0 time by the median sasso time. The resulting speedups were **2.61–13.59×** for expanded CSS and **2.38–13.65×** for compressed CSS. Sasso finished first in 480 of 480 paired comparisons with that Dart version. The [manifest](../../real-world/projects.json) also lists Carbon, which requires generated sources and has no standalone timing.

## Expanded CSS

Each cell gives median milliseconds / median peak RSS in MiB. A dash marks a compile error. [Individual times, peak RSS, errors, CSS byte counts and hashes](frameworks.csv)

| Project | sasso 0.23.2 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 41.87 / 44.2 | 141.61 / 61.3 | 146.13 / 62.2 | 77.11 / 12.3 |
| bulma | 110.20 / 111.4 | 379.01 / 73.6 | 397.34 / 75.5 | — |
| govuk-frontend | 13.33 / 21.5 | 57.47 / 54.9 | 60.71 / 55.0 | — |
| uswds | 147.73 / 106.4 | 1,975.02 / 96.9 | 2,008.43 / 98.9 | — |
| primer-css | 17.45 / 41.5 | 162.01 / 94.5 | 180.08 / 97.0 | 41.01 / 21.1 |
| vuetify | 19.98 / 22.0 | 105.31 / 61.3 | 111.48 / 62.7 | 74.93 / 14.6 |
| quasar | 40.10 / 72.1 | 101.10 / 57.7 | 104.53 / 59.0 | — |
| mastodon | 9.31 / 18.2 | 81.83 / 63.4 | 84.78 / 63.7 | — |
| minimal-mistakes | 11.58 / 20.1 | 53.22 / 51.6 | 57.95 / 52.5 | 18.96 / 8.0 |
| just-the-docs | 4.07 / 11.7 | 26.29 / 30.6 | 27.47 / 32.0 | 9.12 / 8.4 |
| tabler | 68.82 / 99.5 | 201.40 / 78.1 | 214.67 / 79.5 | — |
| adminlte | 55.59 / 56.4 | 180.10 / 66.3 | 187.37 / 67.0 | 99.34 / 14.1 |
| reveal.js | 2.79 / 9.8 | 16.86 / 23.1 | 18.88 / 25.0 | 4.32 / 6.2 |
| font-awesome | 4.89 / 13.9 | 40.90 / 54.4 | 34.66 / 45.7 | 25.33 / 11.4 |
| video.js | 4.78 / 13.7 | 16.78 / 23.1 | 17.75 / 23.0 | — |
| forem | 25.31 / 62.3 | 81.42 / 61.9 | 86.41 / 63.0 | 30.80 / 13.4 |
| nextcloud | 4.99 / 11.7 | 32.54 / 38.1 | 30.58 / 38.5 | — |
| chirpy | 8.34 / 25.6 | 22.53 / 25.7 | 23.68 / 25.5 | 9.13 / 7.6 |
| grafana | 4.73 / 15.8 | 23.20 / 29.4 | 24.30 / 31.2 | — |
| wagtail | 9.04 / 16.0 | 52.74 / 56.1 | 63.96 / 61.0 | — |

The pinned Dart Sass 1.104.1 and sasso produced identical CSS on all 20 expanded inputs. In compressed mode the only differences were indentation in preserved comments on [Bootstrap and Nextcloud](../../../docs/dart-sass-divergences.md#110-indentation-in-preserved-comments-in-compressed-css), adding 8 and 9 bytes respectively. Dart Sass 1.109.0 differed from 1.104.1 on GOV.UK Frontend in both styles.

Grass compiled ten entries in both styles. It used less memory on all ten, took longer by median time and produced different bytes from the pinned Dart compiler on each. Dart Sass 1.109.0 used less memory than sasso on 5 expanded and 5 compressed projects.

### Forem output stability

The driver stopped one compressed run when Grass returned different CSS for Forem between samples. We discarded that run and repeated the full compressed suite with hash checks enabled. In a separate check we compiled `app/assets/stylesheets/crayons.scss` 200 times per compiler using the same compressed options. Sasso and both Dart versions returned the same SHA-256 digest across all 600 invocations. Grass produced four digests. Its most frequent output appeared 194 times and the other three appeared twice each. The differences included changes to selector lists.

## Compressed CSS

Cells show median milliseconds. The [sample data](frameworks.csv) includes memory readings for this style too.

| Project | sasso 0.23.2 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 39.53 | 127.81 | 132.00 | 73.43 |
| bulma | 105.78 | 351.04 | 367.54 | — |
| govuk-frontend | 12.89 | 52.15 | 54.21 | — |
| uswds | 140.22 | 1,884.06 | 1,914.24 | — |
| primer-css | 15.66 | 132.49 | 147.84 | 36.16 |
| vuetify | 18.45 | 94.07 | 97.96 | 70.23 |
| quasar | 39.08 | 90.37 | 93.16 | — |
| mastodon | 9.12 | 69.00 | 72.08 | — |
| minimal-mistakes | 11.09 | 47.21 | 52.48 | 18.09 |
| just-the-docs | 3.71 | 21.26 | 22.46 | 8.13 |
| tabler | 65.90 | 177.03 | 188.05 | — |
| adminlte | 52.71 | 163.12 | 169.16 | 93.67 |
| reveal.js | 2.62 | 13.35 | 14.02 | 3.93 |
| font-awesome | 4.73 | 34.49 | 29.67 | 24.40 |
| video.js | 4.18 | 14.34 | 14.84 | — |
| forem | 24.69 | 68.19 | 76.83 | 28.64 |
| nextcloud | 4.91 | 23.26 | 21.42 | — |
| chirpy | 7.93 | 19.85 | 19.85 | 8.61 |
| grafana | 4.51 | 19.96 | 21.38 | — |
| wagtail | 8.95 | 48.82 | 56.96 | — |

## Parallel CLI

Each process compiled [40 entries](../../corpus/batch) into a fresh directory with expanded CSS and no source maps. The CLI could use one thread on each of 16 physical cores. All 40 outputs matched Dart Sass 1.104.1 at every worker count in every run. After three warmups, twelve rounds measured elapsed time and three further rounds measured peak RSS. [Samples](jobs.json) · [Driver](../0.22.3/jobs.py)

| Workers | Median ms | 25th–75th percentile ms | Peak MiB |
|---|---:|---:|---:|
| 1 | 38.79 | 38.53–39.13 | 7.5 |
| 2 | 20.79 | 20.65–21.68 | 9.7 |
| 4 | 11.61 | 11.52–11.84 | 13.8 |
| 8 | 7.51 | 7.04–7.83 | 22.4 |
| 16 | 5.33 | 5.13–6.53 | 40.2 |

## Reproduction

The AMD Ryzen AI MAX+ 395 host ran Linux 7.2.15 with the performance governor. Inputs and outputs were on tmpfs. The [driver](../../real-world/compare.py) checked each project revision, warmed each successful compiler twice, rotated the engine order for twelve rounds, then collected three separate peak RSS readings with GNU time. Each invocation started a new process, suppressed warnings and wrote one CSS file without a source map. The driver checked the file hash outside the timer. Expanded and [synthetic workloads](native.md) ran concurrently on separate physical cores. We reran the compressed suite on its own core while the Node benchmarks ran on other cores. Worker scaling ran separately.

Use the standalone binaries listed in [the native report](native.md). Set the four binary paths below and run from the repository root with GNU time at `/usr/bin/time`. Use CPUs on distinct physical cores.

```sh
(cd bench/real-world && npm ci --ignore-scripts && node run.mjs setup)
taskset -c 0-15 python3 bench/releases/0.22.3/jobs.py --batch bench/corpus/batch \
  --sasso "$SASSO_BIN" --dart "$DART_104_BIN" --output jobs.json
for style in expanded compressed; do
  cpu=6
  if [ "$style" = compressed ]; then cpu=2; fi
  taskset -c "$cpu" python3 bench/real-world/compare.py --style "$style" \
    --sasso "$SASSO_BIN" --dart-pinned "$DART_104_BIN" \
    --dart-current "$DART_109_BIN" --grass "$GRASS_BIN" --output "$style.json" &
done
wait
```
