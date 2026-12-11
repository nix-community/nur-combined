# Node, WebAssembly and watch in sasso 0.22.3

On the generated 400-component stylesheet, the native Node addon took 6.1 ms per warm synchronous compile, speed Wasm 9.2 ms, size Wasm 20.4 ms, a persistent Dart embedded compiler 61.8 ms and the JavaScript `sass` package 111.7 ms. Starting a new Node process for every compile changed that ordering. Both embedded modes finished ahead of speed Wasm. [Individual timings and artifact hashes](bindings/samples.json)

## Artifacts and machines

The Linux runs used a Ryzen AI Max+ 395, Node 22.23.4, kernel 7.2.15, the performance governor and a warm filesystem cache. The API runs had one logical CPU, numbered 8. The two batches had CPUs 8–11, one thread on each of four physical cores. The single-entry CLI comparison used CPU 9. The source and batch output lived on tmpfs. The Apple watch run used an M2 Max Mac Studio with 32 GB of memory and macOS 26.6.2.

The native executables came from GitHub Releases. On Linux x86-64 and macOS arm64, the executable in the corresponding 0.22.3 npm platform tarball matched its GitHub counterpart byte-for-byte. All reported addon measurements used the registry's platform-specific `.node` file. The top-level package used for timing came from tag `npm-v0.22.3` at `87f1194` with the release workflow's Wasm binaries. After publication we verified the npm tarball against its registry SHA-512 digest. All 24 JavaScript modules, four Wasm modules and four TypeScript declaration files matched the staged files byte-for-byte. The package name, version, exports, CLI entry and optional dependency pins also matched. The two Dart npm packages and the standalone Dart launcher inside the embedded platform package were all version 1.104.1. [Native release](https://github.com/momiji-rs/sasso/releases/tag/v0.22.3) · [Wasm build and publication workflow](https://github.com/momiji-rs/sasso/actions/runs/48741131959)

## Node API

All twelve call paths compiled the same 9,303-byte source string to the same 521,028 bytes of expanded CSS. Each call used `charset: false`, no source map and a silent logger. Each fresh measurement started a new Node process, read the source, loaded the package, compiled once, verified the bytes and exited. For the persistent embedded API, that also opened and closed a compiler. The fresh column is the median of five processes. The steady column times only the compile call. Three new processes per engine each warmed up with 36 calls, timed the next 14 and checked the CSS hash after each call. The table gives the median of their three medians. WebAssembly tiering continued well beyond the first three calls. [Input](../../corpus/generated/large.scss) · [API benchmark](bindings/api.mjs)

| API | Fresh sync (ms) | Steady sync (ms) | Fresh async (ms) | Steady async (ms) |
| --- | ---: | ---: | ---: | ---: |
| sasso/native | 37.8 | 6.1 | 39.8 | 6.3 |
| sasso, size Wasm | 229.1 | 20.4 | 1,050.1 | 30.5 |
| sasso/speed, speed Wasm | 516.6 | 9.2 | 1,913.8 | 16.1 |
| sass, JavaScript | 754.9 | 111.7 | 944.2 | 192.6 |
| sass-embedded, module-level compile | 200.3 | 92.4 | 178.2 | 70.3 |
| sass-embedded, reusable compiler | 199.9 | 61.8 | 177.5 | 61.2 |

The reusable embedded rows call `initCompiler()` or `initAsyncCompiler()` once per process. The module-level rows call `compileString()` or `compileStringAsync()` on the package each time. Async samples await one compile at a time. On this one-core setup, a new Node process running Dart embedded finished sooner than either Wasm variant, and JavaScript Sass finished sooner than both async Wasm variants. Increasing the core allowance can change V8's compilation time.

| Release Wasm file | Bytes | Gzip bytes |
| --- | ---: | ---: |
| `sasso.wasm` | 1,099,503 | 465,085 |
| `sasso.speed.wasm` | 2,041,871 | 761,200 |
| `sasso.async.wasm` | 2,101,516 | 721,833 |
| `sasso.speed.async.wasm` | 3,283,255 | 1,139,241 |

Gzip used level 9, a zero timestamp and no filename. The figures cover the individual modules. The Wasm crate installs the scoped arena allocator. [Build configuration](../../../wasm/build.sh) · [Allocator](../../../wasm/src/lib.rs)

## Fresh CLI invocations

Each run started a new process and wrote every CSS file into a fresh output directory. Arms ran in shuffled order across six blocks. The table gives the median of the last five. Output validation and directory creation ran outside the timer. The Node CLI ran directly through Node, with package management and downloads outside the measurements. The matched arm put the exact release binary first on `PATH` and used the normal version check. The native and Wasm arms disabled delegation and selected their respective engines. The CLI selects the speed build for Wasm.

| CLI | 40 generated entries (ms) | 138 Lila entries (ms) | One Lila entry with source map (ms) |
| --- | ---: | ---: | ---: |
| sasso binary, 1 worker | 44.8 | 498.4 | 4.3 |
| sasso binary, 4 workers | 12.9 | 143.8 | — |
| Node CLI → matched binary, 1 worker | 66.8 | 520.6 | 25.6 |
| Node CLI → matched binary, 4 workers | 33.6 | 169.1 | — |
| Node CLI, native addon, 1 worker | 73.3 | 558.5 | 29.5 |
| Node CLI, native addon, 4 workers | 36.8 | 181.3 | — |
| Node CLI, Wasm, 1 worker | 236.6 | 911.3 | 537.3 |
| Node CLI, Wasm, 4 workers | 310.2 | 669.9 | — |
| Dart Sass standalone | 199.7 | 774.6 | 14.6 |

Both batches used compressed CSS and no source map. All 40 generated files agreed across engines. For Lila, both compilers accepted the same 138 of 148 entries after generating the upstream theme variables and leaving project npm dependencies uninstalled. All sasso engines agreed on every successful entry. In both compressed and expanded output, 137 of those 138 files matched Dart. The difference was `ui/learn/css/build/learn.scss`. All 138 external maps with embedded sources matched Dart byte-for-byte. The single-entry column compiled `ui/analyse/css/build/analyse.forecast.scss` with `--embed-sources` and verified both files. Dart finished ahead of the Wasm CLI for the 40-entry batch and the single-worker Lila runs. [Lila revision](https://github.com/lichess-org/lila/tree/87d8fbeb7c93dff291e8a9061e511a7cbc1422c1) · [Upstream theme generation and build flags](https://github.com/lichess-org/lila/blob/87d8fbeb7c93dff291e8a9061e511a7cbc1422c1/ui/.build/src/sass.ts)

## Watch latency

Each sample started a fresh watcher, waited for the banner and correct initial CSS, then atomically replaced a loaded partial in the same directory. Twelve settle delays spaced across a full second (592–1,508 ms) sampled different phases of the polling cycle. Engine order and delay order were shuffled. The timer started at rename and ended when the output contained exactly the new CSS. A 1 ms loop observed the output. All 96 saves completed within the 20 s deadline. The Linux watch fixture used btrfs and CPU 9. The Apple fixture used APFS.

| Watch command | Linux median (ms) | Apple median (ms) |
| --- | ---: | ---: |
| Node CLI, native addon, default watch | 2.4 | 12.9 |
| sasso native binary | 25.6 | 29.6 |
| Dart Sass standalone, default watch | 27.3 | 140.7 |
| Dart Sass standalone, `--poll` | 561.3 | 559.7 |

These are application-level save-to-CSS latencies on two machines. The 552 ms notification latency and dropped notifications in the September report came from a separate raw `fs.watch` experiment. [Historical watch measurements](../../watch.md)

## Reproduction

Use a scratch npm installation with Node 22.23.4 and the three pinned packages. The commands below use the CLI executable and addon from the Linux platform package. On macOS arm64 the corresponding packages end in `darwin-arm64`. Use ordinary affinity for the Apple watch run.

```sh
repo=$(git rev-parse --show-toplevel)
drivers="$repo/bench/releases/0.22.3/bindings"
work=$(mktemp -d)
npm install --prefix "$work" sasso@0.22.3 sass@1.104.1 sass-embedded@1.104.1
binary="$work/node_modules/sasso-native-linux-x64-gnu/sasso"
dart="$work/node_modules/sass-embedded-linux-x64/dart-sass/sass"
taskset -c 8 python3 "$drivers/run.py" api --work "$work" >api.jsonl

git clone --no-checkout https://github.com/lichess-org/lila.git "$work/lila"
git -C "$work/lila" checkout --detach 87d8fbeb7c93dff291e8a9061e511a7cbc1422c1
python3 "$drivers/prepare_lila.py" "$work" "$dart"
for case in batch lila; do
  taskset -c 8-11 python3 "$drivers/run.py" "$case" --work "$work" \
    --binary "$binary" --dart "$dart" >"$case.jsonl"
done
for case in one watch; do
  taskset -c 9 python3 "$drivers/run.py" "$case" --work "$work" \
    --binary "$binary" --dart "$dart" >"$case.jsonl"
done
```

The published packages install the code verified above. The measurement data includes the release tag, npm integrity digest, binary hashes, individual API and CLI samples, and watch observations. [Measurement data](bindings/samples.json) · [Published npm package](https://www.npmjs.com/package/sasso/v/0.22.3)
