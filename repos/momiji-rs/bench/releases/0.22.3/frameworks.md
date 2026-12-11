# Framework benchmarks for sasso 0.22.3

The release CLI finished all 20 standalone projects in both output styles. Its speedup over native Dart Sass 1.109.0, measured as Dart time divided by sasso time, ranged from 2.52× to 13.19× for expanded CSS and from 2.43× to 13.10× for compressed CSS. It finished first in all 480 paired runs against that version. The manifest also lists Carbon. Its checkout requires generated sources, so it has no standalone timing. [Pinned projects, dependencies and entry points](../../real-world/projects.json)

## Time, memory and CSS

Each expanded cell gives **median milliseconds / median peak MiB** (twelve fresh processes for time and three for RSS). A dash means the compiler returned an error. The CSV records the error, exact output size and SHA-256, all twelve wall times and all three peak RSS readings for each compiler, project and style. [Individual samples](frameworks.csv)

| Project | sasso 0.22.3 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 44.43 / 52.2 | 137.23 / 61.8 | 141.62 / 62.1 | 76.83 / 13.0 |
| bulma | 111.89 / 123.4 | 371.39 / 74.1 | 386.03 / 74.8 | — |
| govuk-frontend | 14.74 / 25.8 | 58.68 / 54.9 | 60.89 / 55.0 | — |
| uswds | 150.44 / 128.5 | 1,961.16 / 96.5 | 1,983.69 / 99.1 | — |
| primer-css | 22.45 / 85.5 | 156.97 / 93.6 | 176.85 / 96.2 | 39.52 / 21.7 |
| vuetify | 20.52 / 26.1 | 104.90 / 61.1 | 108.95 / 63.0 | 74.60 / 15.4 |
| quasar | 41.83 / 82.0 | 101.67 / 57.8 | 105.20 / 59.0 | — |
| mastodon | 11.66 / 34.3 | 83.25 / 63.4 | 85.70 / 63.7 | — |
| minimal-mistakes | 13.03 / 24.0 | 52.93 / 51.6 | 59.14 / 52.5 | 19.39 / 8.7 |
| just-the-docs | 4.69 / 13.6 | 26.14 / 30.6 | 29.84 / 33.0 | 9.18 / 8.9 |
| tabler | 72.98 / 115.4 | 200.85 / 77.9 | 212.24 / 79.9 | — |
| adminlte | 60.22 / 66.4 | 180.71 / 65.9 | 187.73 / 67.0 | 100.45 / 14.6 |
| reveal.js | 3.50 / 11.5 | 17.35 / 23.1 | 18.87 / 25.0 | 4.56 / 6.9 |
| font-awesome | 5.99 / 21.6 | 41.10 / 54.4 | 34.80 / 45.7 | 25.58 / 11.9 |
| video.js | 5.17 / 13.9 | 17.20 / 23.1 | 17.71 / 23.0 | — |
| forem | 27.35 / 72.5 | 83.98 / 61.9 | 88.70 / 63.2 | 31.75 / 13.9 |
| nextcloud | 6.01 / 15.8 | 34.98 / 37.9 | 32.48 / 38.5 | — |
| chirpy | 9.15 / 27.8 | 24.12 / 25.9 | 24.74 / 25.7 | 9.53 / 8.1 |
| grafana | 5.51 / 19.8 | 24.46 / 29.3 | 26.19 / 31.2 | — |
| wagtail | 10.88 / 26.0 | 55.41 / 56.3 | 67.92 / 60.9 | — |

Against grass, sasso had the lower median on all ten shared workloads in both styles. Chirpy was closest. Expanded CSS took 9.15 ms for sasso and 9.53 ms for grass, with quartiles of 9.03–9.33 and 9.49–9.60 ms respectively. Grass won one of twelve rounds in each style and used less peak memory on **all ten** shared workloads. Dart Sass 1.109.0 used less memory than sasso on six expanded workloads and seven compressed ones.

Expanded CSS from sasso matched the pinned Dart CLI byte-for-byte on **20/20** projects. Compressed CSS matched on **18/20**. Only whitespace in preserved license comments differed for Bootstrap (+8 bytes) and Nextcloud (+9 bytes). Grass compiled ten entries, with different CSS bytes from the oracle on each in both styles. SHA-256 comparisons include formatting. Dart Sass 1.109.0 itself differed from the 1.104.1 oracle on GOV.UK Frontend in both styles. [Known output differences](../../../docs/dart-sass-divergences.md)

## Compressed CSS

All values below are median milliseconds. Peak memory and individual rounds are in the same CSV.

| Project | sasso 0.22.3 | Dart 1.104.1 | Dart 1.109.0 | grass 0.13.4 |
|---|---:|---:|---:|---:|
| bootstrap | 45.08 | 139.31 | 144.33 | 77.95 |
| bulma | 111.56 | 369.41 | 387.00 | — |
| govuk-frontend | 14.42 | 56.33 | 58.58 | — |
| uswds | 150.36 | 1,929.24 | 1,970.38 | — |
| primer-css | 21.59 | 147.11 | 164.42 | 39.62 |
| vuetify | 20.62 | 103.70 | 108.40 | 75.16 |
| quasar | 41.95 | 99.71 | 103.77 | — |
| mastodon | 11.80 | 82.94 | 84.82 | — |
| minimal-mistakes | 13.10 | 52.07 | 58.17 | 19.50 |
| just-the-docs | 4.68 | 25.25 | 26.05 | 8.97 |
| tabler | 72.27 | 194.21 | 205.36 | — |
| adminlte | 59.98 | 177.76 | 184.35 | 100.40 |
| reveal.js | 3.34 | 14.93 | 15.37 | 4.29 |
| font-awesome | 5.53 | 37.17 | 30.81 | 24.69 |
| video.js | 4.96 | 15.71 | 16.00 | — |
| forem | 26.69 | 73.07 | 82.52 | 30.36 |
| nextcloud | 6.02 | 25.54 | 24.01 | — |
| chirpy | 8.92 | 21.43 | 21.65 | 9.21 |
| grafana | 5.40 | 21.76 | 23.01 | — |
| wagtail | 10.53 | 52.32 | 63.22 | — |

## Parallel CLI

A separate test gave the sasso CLI access to one logical CPU on each of the 16 physical cores. Every worker count compiled the same 40 entries into a fresh directory using expanded CSS with source maps disabled. All 40 files matched the pinned Dart CLI in every run. On this batch, doubling the workers from eight to 16 saved a further 1.16 ms and used about 20 MiB more memory. [Raw samples](jobs.json) · [Driver](jobs.py)

| Workers | Median ms | 25th–75th percentile ms | Peak MiB |
|---:|---:|---:|---:|
| 1 | 39.25 | 38.90–39.62 | 7.2 |
| 2 | 20.86 | 20.75–21.12 | 9.4 |
| 4 | 11.87 | 11.42–12.10 | 13.8 |
| 8 | 7.14 | 6.95–7.34 | 23.1 |
| 16 | 5.98 | 5.65–6.19 | 43.3 |

Run `taskset -c 0-15 python3 bench/releases/0.22.3/jobs.py --batch bench/corpus/batch --sasso "$SASSO_BIN" --dart "$DART_104_BIN" --output jobs.json` on a host with those CPUs on separate physical cores. The first three batches at each worker count warm the cache. The next twelve measure time, and three additional batches measure peak RSS.

## Reproduction

Run on Linux x86-64, AMD Ryzen AI MAX+ 395, 16 physical cores, 125 GiB RAM, performance governor, on 2026-12-11. Each compiler ran in a fresh process pinned to one logical CPU. Expanded and compressed used separate physical cores. Other benchmark suites used different cores on the same host. The filesystem cache was warm and the source and destination were on tmpfs. Each invocation compiled one entry, suppressed warnings and wrote expanded or compressed CSS with source maps disabled.

The driver verifies the project checkout against the manifest. It warms each successful compiler twice, rotates the order of the engines over twelve rounds and verifies the written CSS outside the timed interval. Three separate invocations under GNU time measure maximum resident memory. Paired wins compare results within the same project, style and round. The release binaries for sasso and both Dart versions came from GitHub. Grass was built using `cargo install --locked grass --version 0.13.4`. [Benchmark driver](../../real-world/compare.py)

Use a checkout on tmpfs, set `TMPDIR` to a tmpfs directory and run the following from the repository root with GNU time installed and the four CLI paths pointing to the stated versions.

```sh
(cd bench/real-world && npm ci --ignore-scripts && node run.mjs setup)
for style in expanded compressed; do
  cpu=6
  if [ "$style" = compressed ]; then cpu=2; fi
  taskset -c "$cpu" python3 bench/real-world/compare.py --style "$style" \
    --sasso "$SASSO_BIN" --dart-pinned "$DART_104_BIN" \
    --dart-current "$DART_109_BIN" --grass "$GRASS_BIN" --output "$style.json"
done
```
