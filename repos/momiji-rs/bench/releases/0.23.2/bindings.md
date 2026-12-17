# Node, WebAssembly and watch benchmarks for sasso 0.23.2

The [npm package](https://www.npmjs.com/package/sasso/v/0.23.2) and its Linux x86-64 GNU platform package came from the registry. We checked both tarballs against the registry’s SHA-512 integrity values before installing them. The bundled CLI was byte-identical to the [GitHub release](https://github.com/momiji-rs/sasso/releases/tag/v0.23.2). All three Dart implementations used version 1.104.1. [Registry integrity values, binary hashes and individual samples](bindings.json)

We ran these tests on December 15, 2026 with Node 22.23.4 on an AMD Ryzen AI MAX+ 395 running Linux 7.2.15 with the performance governor. The CPU numbers below refer to distinct physical cores. The filesystem cache was warm.

## Node API

All twelve paths produced the same 521,028 CSS bytes from the [9,303-byte input](../../corpus/generated/large.scss), with no charset marker or source map. The [driver](../0.22.3/bindings/api.mjs) verified the CSS hash after every call. The API ran on CPU 8.

| Node API | Fresh sync (ms) | Warm sync (ms) | Fresh async (ms) | Warm async (ms) |
|---|---:|---:|---:|---:|
| sasso/native | 40.71 | 6.15 | 38.73 | 6.26 |
| sasso, size Wasm | 276.14 | 20.19 | 1,225.40 | 30.27 |
| sasso/speed, speed Wasm | 639.14 | 9.20 | 2,188.01 | 15.82 |
| sass, JavaScript | 812.01 | 111.13 | 1,017.89 | 191.94 |
| sass-embedded, module-level | 217.01 | 93.86 | 192.96 | 70.84 |
| sass-embedded, reused compiler | 220.26 | 64.04 | 194.50 | 61.71 |

The fresh column includes Node startup, loading the module, reading the input, one compile, verification and shutdown. Each value is the median of five processes. Warm timings cover only the compile call after 36 warmups. Each of three processes measured 14 calls and the table reports the median of those three medians. Async calls ran sequentially. The reused embedded compiler initialized once per process.

| Wasm module | Bytes | Gzip bytes |
|---|---:|---:|
| `sasso.async.wasm` | 2,133,652 | 729,240 |
| `sasso.speed.async.wasm` | 3,285,553 | 1,140,057 |
| `sasso.speed.wasm` | 2,035,875 | 761,287 |
| `sasso.wasm` | 1,110,920 | 469,498 |

Gzip used level 9, zero timestamp and no filename. The two async modules support asynchronous importers.

## CLI and output checks

Each command ran in a fresh process with a fresh output directory on tmpfs. Columns report median elapsed time for the last five of six shuffled rounds. Output hashing ran outside the timer. The matched binary was first on `PATH`. The other Node modes disabled delegation and selected their engines explicitly. The two compressed batches used CPUs 8–11 and disabled source maps. The single entry used CPU 9 and `--embed-sources`.

| CLI | 40 files (ms) | 138 Lila entries (ms) | One entry with map (ms) |
|---|---:|---:|---:|
| sasso CLI, 1 worker | 44.1 | 477.2 | 3.3 |
| sasso CLI, 4 workers | 12.9 | 134.9 | — |
| Node CLI → matched binary, 1 worker | 65.8 | 500.7 | 24.9 |
| Node CLI → matched binary, 4 workers | 34.8 | 159.4 | — |
| Node CLI, native addon, 1 worker | 72.2 | 541.1 | 27.9 |
| Node CLI, native addon, 4 workers | 37.7 | 171.8 | — |
| Node CLI, speed Wasm, 1 worker | 239.2 | 919.0 | 526.1 |
| Node CLI, speed Wasm, 4 workers | 296.9 | 659.7 | — |
| Dart Sass standalone | 198.6 | 771.8 | 14.4 |

All engines agreed on the [40 generated files](../../corpus/batch). The [Lichess revision](https://github.com/lichess-org/lila/tree/87d8fbeb7c93dff291e8a9061e511a7cbc1422c1) supplied 148 entry points. We generated the upstream theme wrapper and left Lila dependencies uninstalled. Both compilers accepted the same 138 entries. Sasso matched Dart on 137 in each style, differing on `ui/learn/css/build/learn.scss`. All 138 expanded source maps matched byte-for-byte. The single-entry run used `ui/analyse/css/build/analyse.forecast.scss`. [Output checker](../0.23.1/check_lila.py)

## Atomic saves

Each command started twelve fresh watchers on CPU 9 with a btrfs fixture. After the initial CSS and ready message appeared, the driver waited 592–1,508 ms before replacing an imported partial by atomic rename. The delays sample different polling phases. The timer started at rename and stopped when a 1 ms polling loop read the expected CSS. All 48 saves completed within 20 seconds.

| Watch command | Median ms |
|---|---:|
| Node CLI, native addon | 1.3 |
| sasso CLI | 28.2 |
| Dart Sass standalone | 27.1 |
| Dart Sass standalone with `--poll` | 559.7 |

## Reproduction

The [runner](../0.22.3/bindings/run.py) and [Lila preparation](../0.22.3/bindings/prepare_lila.py) are unchanged. Use tmpfs for the work directory and batch outputs and a btrfs directory for the watch fixture. The recorded run used an archive of Lila's UI sources verified with `git get-tar-commit-id`. The commands below check out the same commit directly.

```sh
drivers=bench/releases/0.22.3/bindings
work=$(mktemp -d)
npm install --prefix "$work" --ignore-scripts sasso@0.23.2 sass@1.104.1 sass-embedded@1.104.1
binary="$work/node_modules/sasso-native-linux-x64-gnu/sasso"
dart="$work/node_modules/sass-embedded-linux-x64/dart-sass/sass"
git clone --no-checkout https://github.com/lichess-org/lila.git "$work/lila"
git -C "$work/lila" checkout --detach 87d8fbeb7c93dff291e8a9061e511a7cbc1422c1
python3 "$drivers/prepare_lila.py" "$work" "$dart"
python3 bench/releases/0.23.1/check_lila.py "$work" "$binary" "$dart"
for case in batch lila one; do
  cpus=8-11
  if [ "$case" = one ]; then cpus=9; fi
  taskset -c "$cpus" python3 "$drivers/run.py" "$case" --work "$work" \
    --binary "$binary" --dart "$dart" >"$case.jsonl"
done
TMPDIR="$HOME/.cache" taskset -c 9 python3 "$drivers/run.py" watch --work "$work" \
  --binary "$binary" --dart "$dart" >watch.jsonl &
taskset -c 8 python3 "$drivers/run.py" api --work "$work" >api.jsonl
wait
```
