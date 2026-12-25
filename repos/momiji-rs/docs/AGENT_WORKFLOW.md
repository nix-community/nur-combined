# Working on sasso with parallel agents

How to run several AI agents (or several people) on this repository at once
without their work colliding: what may run concurrently, how to isolate it, and
what a change has to prove before it lands.

Verified against 0.22.1 on 2026-12-10. Build and test layout, and what each
command does, are in [`AGENTS.md`](../AGENTS.md); the only commands here are
the landing sequence, kept in one place so it can be run top to bottom.

## Where the project is

Measured 2026-12-10 at the pinned suite: **every failing case is under
`core_functions/color`**, nearly all in `color/to_space` (the current counts
are in `spec/BASELINE.json`). The failures form one bucket, so conformance
work does not split across agents. What runs in parallel is independent
fixes, performance work and the language wrappers.

## What can run at the same time

The question for any two pieces of work is whether they edit the same hot file
or add a variant to the same shared enum.

**Safe to run concurrently**

- Read-only triage: bucketing `spec/results.json`, `spec/diffstat.py`,
  `spec/quick_diff.py`, probing dart-sass. No source is written.
- Built-in functions in **different families**. Each family is its own module
  under `core/src/builtins/` with its own `try_call` and `NAMES`. The one
  shared file is `core/src/builtins/mod.rs`, where each module's members sit
  in their own `*_MEMBERS` table, so two families edit different regions of it.
- The wrappers — `wasm/`, `napi/`, `ffi/` — against each other and against
  compiler work, as long as the compiler's public API is not changing under
  them. They are separate crates outside the workspace.
- The CLI (`src/main.rs`, `src/watch.rs`, `src/localtime/`) against the
  compiler in `core/`.
- New diagnostics fixtures (new files under `tests/fixtures/diagnostics/`).

**One at a time**

- A new variant of `Stmt` or `Expr` (`core/src/ast.rs`), `Value`
  (`core/src/value.rs`) or `OutNode` (`core/src/eval/mod.rs`). The matches on
  them are exhaustive and spread across the parser, the evaluator, `emit.rs`,
  `ast_writer.rs` (writes `Expr` back out) and `host_fn.rs` (serializes
  `Value` across the embedder boundary), so two such changes conflict in every
  one of those files — and can interact semantically even where the merge is
  clean.
- Anything restructuring statement evaluation in `core/src/eval/mod.rs`, the
  `@extend` engine in `core/src/selector/mod.rs`, or the number and color
  writers in `value.rs` / `emit.rs`. These have ordering invariants that only
  the full suite checks.
- Performance work on the same path. Two branches that each measure a gain on
  the same code do not add up; land one, re-measure the other.
- Re-pinning sass-spec or dart-sass. It moves every expectation at once; no
  other conformance work should be in flight.

**Files every branch touches.** `CHANGELOG.md` (`[Unreleased]`), the
`spec/BASELINE*.json` pair, and the places the pass count is written down
(`README.md`, `docs/dart-sass-divergences.md`, `spec/REPORT.md`, the note at the
top of `docs/CONFORMANCE_ROADMAP.md`). Parallel
branches will conflict here textually. That is expected and resolved when
integrating — see below; do not serialize otherwise independent work to avoid
it.

## Isolating the work

One git worktree and one branch per topic (`fix/<topic>-<issue>`,
`perf/<topic>`, `feat/<topic>`). Tell the agent which commit to branch from
rather than assuming it starts where you are.

- **The spec suite is not in a new worktree.** `spec/sass-spec/` is gitignored.
  Either `bash spec/fetch.sh`, or symlink a copy another checkout already
  fetched (`ln -s <main checkout>/spec/sass-spec spec/sass-spec`) — the symlink
  form is ignored too, and `spec/check_baseline.py` scores through it
  (verified 2026-12-10).
- **Each worktree builds its own `target/`.** On arm64 macOS (M2 Max) a cold
  `cargo build --release` took 39 s and each full ratchet run 3–4 minutes
  (2026-12-10). Concurrent builds and suite runs contend for the same cores,
  so N agents on one machine give well under N× the throughput. Do not take
  a benchmark while other agents are building.
- **Worktrees nested inside the repository are fine**, including for the
  wrapper crates: each carries its own empty `[workspace]`, so Cargo's upward
  manifest walk stops there.
- **Keep worktrees on durable storage**, not a temporary directory that gets
  cleaned up.
- **Commit as soon as the work verifies.** A commit on a side branch implies
  nothing about pushing or merging, and it survives the worktree being
  removed; verified work left uncommitted does not.

## What a change carries

One topic per commit, and the commit is self-contained:

1. The change.
2. A test that locks it in — a golden in `tests/integration.rs`, or a
   diagnostics fixture — whose expected output was **produced by the pinned
   dart-sass**, not written by hand.
3. The baseline bump, in the same commit, if either pass count moved.
4. A `CHANGELOG.md` entry if it is user-visible, and a row in
   `docs/dart-sass-divergences.md` if the fix is deliberately partial.
5. A message that states what was measured, for example
   `Compressed passing 14,009 -> 14,037 of 14,258; expanded 14,107 -> 14,114`.

A feature without its test, or a baseline bump without the change that earned
it, cannot be reverted cleanly.

## What it has to prove before it lands

Run on the branch, against the full suite. `--filter` is for the inner loop
only: cross-feature regressions are by definition outside the filter.

```sh
# on the base commit
cargo build --release
python3 spec/check_baseline.py
python3 spec/check_baseline.py --style compressed
cp spec/results.json spec/results-before.json
cp spec/results-compressed.json spec/results-compressed-before.json

# on the candidate
cargo build --release
python3 spec/check_baseline.py                     # expanded ratchet
python3 spec/check_baseline.py --style compressed  # compressed ratchet
python3 spec/regress.py spec/results-before.json spec/results.json   # REGRESSIONS: 0
python3 spec/regress.py spec/results-compressed-before.json spec/results-compressed.json   # REGRESSIONS: 0
cargo fmt --all --check
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features
SASSO_PARITY=1 SASS_BIN=<pinned dart-sass> cargo test --test parity
```

- **No per-case regression**, not merely a non-negative total. A net `+N` can
  hide cases that stopped passing; `spec/regress.py` lists both directions and
  exits 1 on any regression.
- **A performance change must be byte-identical**: zero gained and zero
  regressed in both styles, plus the CodSpeed result on the pull request.
- **An agent's report is not evidence.** Have a second, independent pass
  re-run the checks from the commit on a clean tree. Check behaviour against
  dart-sass itself rather than against tests written in the same run: such a
  test can record a divergence from dart-sass as the expected value, and the
  suite still passes.
- For a change to a wrapper, that wrapper's own build and tests
  (`AGENTS.md` → *Crates outside the workspace*); the root checks do not reach
  it.

## Landing several branches

Branches land one at a time, through pull requests, with CI as the gate.

After each one merges, every branch still open takes the new `master` and
**re-measures the full suite** before it lands. Two things make this
non-negotiable:

- A clean textual merge can still be a semantic regression — two changes to
  number formatting, or a new built-in shadowing a name another change relied
  on.
- **Pass counts are measured, never summed.** Two branches that each raised
  the count from the same base may have fixed overlapping cases. Resolve a
  `BASELINE*.json` conflict by running the ratchet on the merged tree and
  writing down what it reports, then update the same number wherever else it
  appears.

If integrating a branch drops a case that was passing, stop there: fix it in a
commit that also adds a golden capturing the interaction, then continue.
