# Framework benchmarks for sasso 0.23.1

On December 15, 2026, the [Linux x86-64 GNU release](https://github.com/momiji-rs/sasso/releases/tag/v0.23.1) compiled all 20 standalone projects. For each project we divided the median native Dart Sass 1.109.0 time by the median sasso time. The resulting speedups were **2.61–13.41×** for expanded CSS and **2.59–13.02×** for compressed CSS. Sasso finished first in all 480 paired comparisons with that Dart version. The [manifest](../../real-world/projects.json) also lists Carbon, which requires generated sources and has no standalone timing.

## Expanded CSS

Each cell gives median milliseconds / median peak RSS in MiB. A dash marks a compile error. [Individual times, peak RSS, errors, CSS byte counts and hashes](frameworks.csv)

| Project | sasso 0.23.1 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 42.73 / 44.2 | 143.58 / 61.3 | 148.04 / 62.2 | 78.40 / 11.9 |
| bulma | 113.36 / 111.4 | 381.00 / 74.6 | 400.17 / 74.8 | — |
| govuk-frontend | 13.89 / 21.6 | 58.70 / 55.1 | 61.60 / 55.0 | — |
| uswds | 150.48 / 106.5 | 1,978.75 / 96.3 | 2,017.89 / 99.0 | — |
| primer-css | 17.86 / 41.4 | 163.33 / 94.4 | 182.36 / 96.4 | 41.29 / 21.1 |
| vuetify | 20.36 / 22.0 | 106.99 / 61.1 | 112.87 / 62.9 | 75.04 / 14.6 |
| quasar | 40.39 / 71.8 | 101.43 / 57.9 | 105.46 / 59.0 | — |
| mastodon | 9.52 / 18.2 | 82.18 / 63.6 | 84.53 / 63.8 | — |
| minimal-mistakes | 11.89 / 20.0 | 52.83 / 51.6 | 58.14 / 52.5 | 19.13 / 8.1 |
| just-the-docs | 4.18 / 11.5 | 26.99 / 30.6 | 27.13 / 32.0 | 9.05 / 8.3 |
| tabler | 69.54 / 99.5 | 201.06 / 79.1 | 214.23 / 79.6 | — |
| adminlte | 56.29 / 56.4 | 179.44 / 66.0 | 190.03 / 66.7 | 100.32 / 14.0 |
| reveal.js | 2.88 / 9.6 | 17.05 / 23.1 | 18.44 / 25.0 | 4.25 / 6.3 |
| font-awesome | 5.19 / 13.9 | 41.82 / 54.4 | 35.21 / 45.7 | 25.46 / 11.4 |
| video.js | 4.76 / 13.5 | 17.41 / 23.1 | 17.99 / 23.0 | — |
| forem | 25.56 / 62.3 | 83.45 / 61.8 | 89.21 / 63.2 | 32.19 / 13.4 |
| nextcloud | 5.15 / 11.5 | 33.54 / 37.9 | 31.86 / 38.5 | — |
| chirpy | 8.72 / 25.8 | 23.91 / 25.9 | 24.18 / 25.7 | 9.52 / 7.6 |
| grafana | 4.90 / 15.6 | 24.04 / 29.4 | 25.57 / 31.2 | — |
| wagtail | 9.27 / 16.0 | 53.19 / 56.1 | 63.97 / 61.0 | — |

The pinned Dart Sass 1.104.1 and sasso produced identical CSS on all 20 expanded inputs. In compressed mode the only differences were indentation in preserved comments on [Bootstrap and Nextcloud](../../../docs/dart-sass-divergences.md#110-indentation-in-preserved-comments-in-compressed-css), adding 8 and 9 bytes respectively. Dart Sass 1.109.0 differed from 1.104.1 on GOV.UK Frontend in both styles.

Grass compiled ten entries in both styles. It used less memory on all ten, took longer by median time and produced different bytes from the pinned Dart compiler on each. Dart Sass 1.109.0 used less memory than sasso on five projects in each style.

## Compressed CSS

Cells show median milliseconds. The [sample data](frameworks.csv) includes memory readings for this style too.

| Project | sasso 0.23.1 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 43.02 | 142.02 | 145.93 | 78.16 |
| bulma | 112.77 | 377.46 | 394.81 | — |
| govuk-frontend | 14.12 | 58.41 | 60.90 | — |
| uswds | 154.06 | 1,971.90 | 2,006.12 | — |
| primer-css | 16.89 | 151.11 | 166.69 | 41.09 |
| vuetify | 20.34 | 102.99 | 108.36 | 74.81 |
| quasar | 40.12 | 100.05 | 103.77 | — |
| mastodon | 9.60 | 80.83 | 83.17 | — |
| minimal-mistakes | 12.05 | 51.57 | 57.00 | 19.01 |
| just-the-docs | 4.10 | 25.23 | 26.05 | 8.88 |
| tabler | 69.02 | 201.05 | 211.83 | — |
| adminlte | 56.08 | 179.66 | 186.83 | 100.29 |
| reveal.js | 3.05 | 16.19 | 16.98 | 4.51 |
| font-awesome | 4.92 | 39.27 | 33.06 | 25.36 |
| video.js | 4.92 | 16.87 | 17.65 | — |
| forem | 25.27 | 76.44 | 87.35 | 31.99 |
| nextcloud | 5.35 | 27.76 | 25.53 | — |
| chirpy | 8.62 | 22.40 | 22.98 | 9.52 |
| grafana | 4.82 | 22.42 | 23.99 | — |
| wagtail | 9.52 | 54.66 | 67.23 | — |

## Parallel CLI

Each process compiled [40 entries](../../corpus/batch) into a fresh directory with expanded CSS and no source maps. The CLI could use one thread on each of 16 physical cores. All 40 outputs matched Dart Sass 1.104.1 at every worker count in every run. After three warmups, twelve rounds measured elapsed time and three further rounds measured peak RSS. [Samples](jobs.json) · [Driver](../0.22.3/jobs.py)

| Workers | Median ms | 25th–75th percentile ms | Peak MiB |
|---|---:|---:|---:|
| 1 | 40.59 | 40.22–40.87 | 7.2 |
| 2 | 21.94 | 21.44–22.62 | 9.8 |
| 4 | 12.39 | 12.09–12.73 | 13.8 |
| 8 | 7.25 | 7.16–7.76 | 22.4 |
| 16 | 6.28 | 5.70–6.73 | 41.1 |

## Reproduction

The AMD Ryzen AI MAX+ 395 host ran Linux 7.2.15 with the performance governor. Inputs and outputs were on tmpfs. The [driver](../../real-world/compare.py) checked each project revision, warmed each successful compiler twice, rotated the engine order for twelve rounds, then collected three separate peak RSS readings with GNU time. Each invocation started a new process, suppressed warnings and wrote one CSS file without a source map. The driver checked the file hash outside the timer. The two styles and the [synthetic workloads](native.md) ran concurrently on separate physical cores. Worker scaling ran separately.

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
