# AGENTS.md

This file provides guidance to AI coding agents (Claude Code, Codex, Cursor, Copilot, …) when working with code in this repository. `CLAUDE.md` imports it, so there is one source of truth.

## What this project is

`sasso` is a from-scratch, pure-Rust SCSS/Sass → CSS compiler whose goal is **byte-for-byte parity with a pinned dart-sass** (currently 1.109.0 — the pin lives in `spec/BASELINE.json` and the `parity` job in `.github/workflows/ci.yml`). Two consequences shape almost every change:

- **The oracle is dart-sass's observed output, not the Sass specification.** Expected strings in tests, fixtures and docs are produced by running the pinned dart-sass, never written by hand or inferred from documentation. That includes error messages, warning text, stack frames and source maps, not only CSS.
- **Zero runtime dependencies is a hard constraint** (pure `std`; the single exception is `chrono`, Windows-only, behind the default `cli-clock` feature, for the CLI's timestamp). This is why the repo carries its own ports of Ryū (`ryu.rs`), musl `pow` (`musl_math.rs`), FxHash, a Source Map encoder and a TZif reader instead of crates. Do not add a dependency to `core/`, `macros/` or the root crate.

## Commands

```sh
cargo build --release          # the binary the conformance harness drives
cargo test                     # root + core + macros (workspace default-members), offline

# One test
cargo test --test integration <test_name>     # an integration suite in tests/
cargo test -p sasso-core --lib <filter>       # compiler unit tests (they live in core/)

# What CI's main job runs — CI sets RUSTFLAGS="-D warnings", so any warning fails
cargo fmt --all --check
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features
```

MSRV is **1.74** and is checked with `cargo check --lib --bins` on that toolchain (the tests cannot build at 1.74; a dev-dependency needs edition 2024). Clippy catches too-new std APIs but not too-new *syntax*, so avoid post-1.74 language features in the library and binary.

### Conformance (the sass-spec ratchet)

```sh
bash spec/fetch.sh                                   # clone the PINNED suite into spec/sass-spec (gitignored)
cargo build --release
python3 spec/check_baseline.py                       # expanded ratchet vs spec/BASELINE.json
python3 spec/check_baseline.py --style compressed    # vs spec/BASELINE_COMPRESSED.json

# Inner loop on one area, then prove zero regressions per case
SASS_BIN=target/release/sasso python3 spec/run_spec.py --filter 'core_functions/color' --out spec/results-after.json --quiet
python3 spec/regress.py BEFORE.json AFTER.json       # exit 1 if any case that passed no longer does
```

- Both ratchets only go up. A change that raises a count **bumps the matching `BASELINE*.json` in the same commit**; CI fails if the count drops below it.
- A net `+N` can hide regressions — use `spec/regress.py` on full-suite results before and after.
- sass-spec only ships *expanded* expectations. Compressed output is scored against `spec/COMPRESSED_EXPECT.txt` (committed digests of dart-sass's compressed output, built by `spec/gen_compressed.py`); `run_spec.py --style=compressed` without `--expect-file` measures nothing.
- `spec/diffstat.py` and `spec/quick_diff.py` triage failures; `spec/REPORT.md` and `spec/STDERR_METRIC.md` document the harness.
- Re-pinning the suite (`spec/fetch.sh --pin=<sha>`) is a deliberate event done together with the dart-sass pin and both baselines, never incidentally.

### Live parity against dart-sass

```sh
SASSO_PARITY=1 SASS_BIN=<path to dart-sass 1.109.0> cargo test --test parity -- --nocapture
```

Opt-in: without `SASSO_PARITY=1` every parity test returns early, so a plain `cargo test` passing says nothing about them. `SASS_BIN` must be the **pinned dart-sass** (`npm install sass@1.109.0 --prefix <dir>`), not whatever `sass` is on `PATH`. The same switch enables gated differentials in `tests/sourcemap.rs`, `tests/cli_sourcemap.rs` and `tests/cli_dart_compat.rs`.

### Crates outside the workspace

`wasm/`, `napi/` and `ffi/` are **excluded** from the workspace (each has its own empty `[workspace]`), so root-level `cargo fmt/clippy/test` never touch them. Run their checks from inside each directory:

```sh
bash wasm/build.sh && node wasm/test.mjs      # both wasm variants (+ asyncify), needs the wasm32-unknown-unknown target; wasm-opt optional
bash napi/build.sh && node napi/test.mjs      # native Node addon; its parity half needs the wasm modules built first
(cd ffi && cargo build --release && python3 examples/smoke.py && python3 examples/importer.py)
nix flake check -L                            # package build, C ABI smoke test, dart-compat check
```

`napi/Cargo.lock` is tracked and pins the root crate by path: a version bump must carry the refreshed lockfile or CI fails.

### Benchmarks

`benches/compile.rs` and `benches/library.rs` (divan via CodSpeed, `cargo codspeed build && cargo codspeed run`) are the per-PR perf gate: the first runs under `ScopedAlloc`, as the CLI ships, the second under Rust's default allocator, as a library embedder gets. `bench/` is a separate shell harness comparing sasso, dart-sass and grass. `bench/corpus/gate/` is generated — edit `bench/scripts/gen_gate_corpora.py`, not the files (`--check` runs in CI). `benches/compile.rs` must stay at that path: CodSpeed keys history on the source path.

## Architecture

### Crate layout

| Path | Crate | Role |
| --- | --- | --- |
| `core/` | `sasso-core` | **The whole compiler.** Depend on it only through `sasso`. |
| `.` (`src/`) | `sasso` | `pub use sasso_core::*` plus the CLI binary (`src/main.rs`, `src/watch.rs`, `src/localtime/`). |
| `macros/` | `sasso-macros` | `sasso::include!` proc macro (feature `macro`); runs the compiler at build time. |
| `wasm/` | `sasso-wasm` | cdylib + the npm package (`wasm/npm/*.mjs`, the dart-sass-compatible JS API and CLI). |
| `napi/` | `sasso-napi` | Native Node addon, shipped as `sasso-native-<target>` npm packages. |
| `ffi/` | `sasso-ffi` | C ABI (cdylib/staticlib + `include/sasso.h`), independently versioned. |

The compiler lives in `sasso-core` rather than the root crate only to break a cycle: the macro crate runs the compiler, and `sasso` re-exports the macro. The CLI reaches a few non-public items through `sasso_core::__private` (path rules, deprecation ids); `sasso` pins `sasso-core` with `=`, so that surface carries no stability promise.

`core`, `macros` and the root share **one version** (`[workspace.package]` plus the `=` pins in `[workspace.dependencies]`) and release together; the npm line carries the same number.

### Compile pipeline (`core/src/lib.rs`)

```
source ─► parser::parse            (Syntax::Scss)
          sass_parser::parse       (Syntax::Sass — rewrites to SCSS, then the same parser)
          parser::parse_plain_css  (Syntax::Css)
       ─► ast::Stylesheet
       ─► eval::validate_declarations
       ─► eval::Evaluator::eval_sheet  ─► Vec<OutNode>   (@extend applied at the end)
       ─► emit::emit / emit_with_map   ─► CSS (+ SourceMap)
```

- **Parser** (`parser/`, over `scanner.rs`): character-level recursive descent, no token stream — SCSS is context-sensitive, so statements are disambiguated by bounded lookahead (`Parser::classify`). Selectors and property names stay as templates (`TplPiece`) because interpolation resolves at eval time.
- **Indented syntax** (`sass_parser.rs`) is a front-end only: it reconstructs brace/semicolon SCSS and reuses the SCSS parser. The reconstruction is **position-preserving** (one output line per source line) so a statement's diagnostic and source-map positions are positions in the `.sass` file; `tests/sass_positions.rs` pins this. The one exception is a loud comment, which is re-serialized to match dart-sass's CSS, so a diagnostic inside its interpolation reports the rendered line.
- **Evaluator** (`eval/`; `mod.rs` is the largest source file) resolves variables, nesting, interpolation, control flow, callables and the `@use`/`@forward` module graph (`modules.rs`), flattening to `OutNode`s. Like dart-sass, a rule's own declarations are emitted before its nested rules bubble out.
- **Selectors / `@extend`** (`selector/`): a structured model parsed from the already-resolved selector string, mirroring dart-sass's closely enough to port its extension/unification algorithm. Output order here is subtle and intentional.
- **Builtins** (`builtins/`): one module per family, each exposing `try_call` and a `NAMES` const directly above it; the dispatcher in `builtins/mod.rs` tries families in turn and falls back to preserving an unknown function as a plain CSS call. `NAMES` is the single source of truth for "is this a builtin": a new builtin is an arm in its family's `try_call` plus its name in that family's `NAMES`. What each `sass:` module contains, with dart-sass's parameter declarations, is answered from the per-module `*_MEMBERS` tables in `builtins/mod.rs`. Tests there pin both sets.
- **Values** (`value.rs`): colors keep full `f64` channels and remember their authored spelling so untransformed literals round-trip; number formatting goes through `ryu.rs`, color math through `musl_math.rs` (platform `powf` differs in the last ulp, which is visible in byte-exact output).
- **Emit** (`emit.rs`): separate expanded and compressed serializers; the source-map collector (`sourcemap.rs`) rides along only on the `compile_with_source_map` path.
- **Diagnostics**: `diag.rs` is a pure re-implementation of dart-sass's snippet renderer; `deprecation.rs` is the registry of deprecation ids and headers; `pathstyle.rs` models POSIX/Windows path spelling as a value so Windows rules are testable on any host. In `compile()`, rendered diagnostics are on only when `Options::url` is set (or `anonymous_diagnostics`); otherwise errors are a one-line `message (line:col)`. `compile_with_source_map()` always gives the evaluator the source, so its evaluation errors are rendered even without a url; its parse errors follow the `compile()` rule.

`compile_inner` and `compile_inner_sm` are near-duplicate pipelines (plain and source-map); a change to setup or error handling usually has to be made in both.

### Cross-cutting mechanisms

- **Scoped bump arena** (`arena.rs`) — the only module allowed `unsafe` (`unsafe_code = "deny"` workspace-wide, with one `#[allow]`). `compile()` brackets the pipeline in an arena scope and **deep-clones the result out before resetting**, so nothing returned may point into the arena. The arena is live only where a binary installs `sasso::ScopedAlloc` as `#[global_allocator]`: the CLI, wasm, napi and `benches/compile.rs` do. `benches/library.rs` deliberately does not, so the two measure different programs: use the first for the shipped CLI, the second for the public library API.
- **Stack guard** (`stack.rs`): recursion points call `stack::check` / `stack::check_at`, which measure stack *bytes* and turn runaway recursion into dart-sass's `Stack Overflow` error instead of a process abort. New recursive paths in the parser, evaluator or selector code need a check (`tests/stack_overflow.rs`).
- **Importers** (`importer.rs`): all file access goes through the `Importer` trait (`FsImporter` is the built-in dart-faithful resolver), which is what makes the library sandbox- and wasm-friendly. The trait is synchronous; wasm (asyncify) and napi (compile thread + channel) each bridge async JS importers their own way.
- **Host functions** (`host_fn.rs`): custom functions cross the embedder boundary as a byte protocol so `Value` never becomes public API; wasm/napi/ffi forward those bytes.

### Tests

- `tests/integration.rs` — offline library goldens; every expected string came from dart-sass. This is where a fix gets its regression test.
- `tests/diagnostics.rs` + `tests/fixtures/diagnostics/` — byte-exact stderr against captured dart-sass output (`<name>.scss`, `.stderr`, `.ascii.stderr`), gated by the `MATCHING` allow-list in the test. The fixtures' `README.md` documents how to capture one (run dart-sass from inside the directory with the bare basename).
- `tests/cli_*.rs`, `tests/version_marker.rs` — drive the real built binary (`CARGO_BIN_EXE_sasso`).
- `.github/windows-known-failures.txt` — tests skipped on the Windows CI job, each tied to an issue; remove the line when the issue closes.

## Conventions

- **A library result has no trailing newline** (matching dart-sass's JS API); only the CLI front-ends (`src/main.rs`, `wasm/npm/cli.mjs`) append one.
- Record measured behaviour, with the dart-sass version and date, in comments and docs — the codebase explains *why* at length and expects new non-obvious decisions to do the same.
- Every known difference from dart-sass is listed in `docs/dart-sass-divergences.md`; add a row (with how it was measured) when a fix is deliberately partial or a divergence is found.
- User-visible changes get an entry under `## [Unreleased]` in `CHANGELOG.md` (Keep a Changelog).
- Commits are conventional (`fix:`, `perf:`, `feat(scope):`, …), one topic each, with a body stating what was measured.
- `rustfmt.toml` sets `max_width = 110`. `missing_docs` is a warning, and warnings fail CI.
- Releases: `vX.Y.Z` tags publish the three crates, the cargo-dist binaries and the C ABI tarballs; `npm-vX.Y.Z` publishes npm and must equal the `Cargo.toml` version. `.github/workflows/release.yml` is cargo-dist-generated but hand-edited (tag filter narrowed to `v[0-9]…`) — re-apply that after any `dist generate`. Never publish an npm `1.x` (those numbers are burned; stable goes to `2.0.0`).

## Docs worth knowing about

- `docs/dart-sass-divergences.md` — current, and the checkable definition of "compatible".
- `bench/perf_audit_*.md` (start with the newest; the 2026-09-15 one measures 0.9.1), `docs/PERF_PLAN_2026-09-16.md`, `docs/REFACTOR_NEXT.md` — where compile time goes, plus lists of optimizations and refactors already measured and rejected. Read before proposing a perf change.
- `docs/AGENT_WORKFLOW.md` — running several agents or worktrees at once: what may run concurrently, per-worktree setup (the spec suite is not in a fresh worktree), and what a branch must prove before it lands.
- `docs/CONFORMANCE_ROADMAP.md`, `docs/REFACTOR_PLAN.md` — **historical**. They describe the early single-crate layout (`src/parser.rs`, `src/eval.rs`); the plans in them have shipped.
