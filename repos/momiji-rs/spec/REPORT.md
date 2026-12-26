# sasso conformance report

A ratchet that measures **sasso** (our hand-rolled pure-Rust SCSS->CSS
compiler) against the OFFICIAL [`sass/sass-spec`](https://github.com/sass/sass-spec)
suite. Goal: 100% of sass-spec, raised over time.

## Pinned spec version

| | |
|---|---|
| repo | `https://github.com/sass/sass-spec.git` |
| commit | **`bcf90e2b5364d07ec9e1d92546b2d04df6031133`** |
| upstream date | 2026-12-08 |
| fetched | 2026-12-25 UTC |

Recorded in [`SPEC_VERSION.txt`](./SPEC_VERSION.txt). The upstream tree is
`.gitignore`'d; re-fetch with `bash spec/fetch.sh`.

## Total case count

**14,513 runnable conformance cases** (cases with either an
`output.css` or an `error` expectation), plus a handful of loose
directory-style cases. `js-api-spec/` (the JavaScript API tests) is excluded --
it tests the JS binding, not the SCSS->CSS language.

Of those, 14,505 are attempted (8 are tagged
`:todo` for dart-sass itself) and **all 14,505 pass in expanded mode**
(11,925 byte-exact CSS + 2,580 error specs correctly
rejected). Compressed output passes 14,503 cases. Regenerate the expanded results with
`SASS_BIN=target/release/sasso python3 spec/run_spec.py`, which writes
`spec/results.json`.

On 2026-12-24 the missing-channel conversion fix recovered 140
`color.to-space()` and two `color.mix()` cases. Returning positive zero
for achromatic saturation recovered two out-of-gamut `color.hwb()` cases.
Both styles gained 144 cases with zero per-case regressions. The live
parity test `missing_channel_groups_across_color_spaces` also exercises
16 source spaces × 8 missing-component masks × 16 destinations per style.

## Breakdown by top-level spec directory

| Directory | Cases | of which error-specs | failing | Notes |
|-----------|------:|---------------------:|--------:|-------|
| `core_functions` | 9165 | 1264 | 0 | built-in functions |
| `values` | 1250 | 490 | 0 | numbers, colors, strings, lists, maps |
| `css` | 991 | 244 | 0 | plain-CSS passthrough, at-rules, comments |
| `non_conformant` | 941 | 107 | 0 | legacy pre-style-guide specs (still valid) |
| `directives` | 913 | 247 | 0 | `@if/@each/@for/@mixin/@extend/@at-root/@use/...` |
| `libsass-closed-issues` | 595 | 94 | 0 | regression tests from libsass issues |
| `expressions` | 250 | 67 | 0 | operator/expression parsing & evaluation |
| `libsass` | 170 | 18 | 0 | libsass-originated tests |
| `callable` | 122 | 16 | 0 | function/mixin argument handling |
| `operators` | 37 | 2 | 0 | arithmetic/comparison operators |
| `libsass-todo-issues` | 29 | 18 | 0 | known-unfixed libsass issues |
| `variables` | 24 | 3 | 0 | variable scoping/defaults |
| `parser` | 22 | 8 | 0 | parser edge cases |
| `libsass-todo-tests` | 4 | 2 | 0 |  |
| **TOTAL** | **14513** | **2580** | **0** | |

### What is skipped

Only **8** of the 14,513 cases are skipped, all of them
tagged `:todo` for dart-sass itself upstream. Everything else is attempted:
the tags that once gated most of the suite (`use`, `extend`, `forward`,
`indented-syntax`) no longer skip anything, because those features are
implemented. The breakdown is regenerated on every run (`skip_breakdown` in
`results.json`), so it stays honest as scope changes.

## dart-sass validation of the harness

On 2026-12-24 the native Linux Dart Sass 1.109.0 CLI passed 14,503 of
14,505 attempted cases with `SASS_BIN=/path/to/sass python3 spec/run_spec.py`.
Only `css/custom_properties/trailing_whitespace:sass/space` and `sass/tab`
differed. The bundled expanded expectations discard trailing whitespace
that the reference compiler retains. The compressed manifest uses the
actual reference output for all 11,925 non-error cases.

The following earlier sample run is retained for historical context.

* **dart-sass version:** `1.101.0` — this section validates the HARNESS,
  not the current pin, and has not been re-run since; the numbers below are
  from that run
* npx cold-starts at ~1s/case, so we validated on representative slices.

| Sample (`--filter`) | total | skip | attempted | PASS | ERROR_EXPECTED | FAIL | PASS% attempted |
|---------------------|------:|-----:|----------:|-----:|---------------:|-----:|----------------:|
| `css/`        (limit 250) | 396 | 146 | 250 | 208 |  42 | **0** | **100.00%** |
| `values/`     (limit 200) | 208 |   8 | 200 |  76 | 124 | **0** | **100.00%** |
| `operators/`  (limit 120) |  37 |   8 |  29 |  29 |   0 | **0** | **100.00%** |
| **combined sample** | 641 | 162 | **479** | 313 | 166 | **0** | **100.00%** |

**Result:** dart-sass scores **100.00% of attempted** across **479 attempted
cases** spanning plain CSS, error specs, values (numbers/colors/lists/maps), and
operators (number formatting / division) -- **0 FAIL**. This confirms the HRX
parser, directory parser, implementation-specific-expectation override, error
categorization, and whitespace normalization are all correct. Error specs are
categorized as `ERROR_EXPECTED` (dart-sass correctly rejecting them), not
counted as failures.

> Reproduce any slice:
> `SASS_BIN=spec/dartsass.sh python3 spec/run_spec.py --filter 'values/' --limit 200`

## How to score sasso

```sh
bash spec/fetch.sh
cargo build --release
python3 spec/check_baseline.py
python3 spec/check_baseline.py --style compressed
```

The two checks write `spec/results.json` and `spec/results-compressed.json`.
For individual cases run `python3 spec/run_spec.py --filter 'operators/'`.
The runner exits non-zero on any failure. CI uses the baseline checks to
guard the passing counts.

### CLI contract sasso must satisfy

`run_spec.py` invokes `sasso --style=<expanded|compressed> <input-file>`,
reads **stdout** for CSS, and treats a **non-zero exit** as "errored" (matched
against error specs). Warnings/deprecations should go to stderr.

## Scoring compressed output

sass-spec ships **one** expectation per case and dart-sass generated all of
them in the default `expanded` style. There is no compressed expectation
anywhere in the suite. So `--style=compressed` scored against `output.css`
fails nearly every success case on whitespace alone -- `[measured 2026-09-19]`
58 PASS out of the 497 non-error cases in the first 600. That is why the
ratchet has only ever scored `expanded`, and why a compressed-only
serialization divergence has never been able to fail CI.

Scoring compressed output needs a second oracle: the compressed CSS a
**reference dart-sass** emits for the same case. Keeping all of it would be
several megabytes, so `spec/COMPRESSED_EXPECT.txt` keeps a 12-hex-char sha256
of each case's *normalized* compressed output -- the same normalization the
byte-exact comparison applies -- one case per line:

```
# style: compressed
# dart_sass: 1.109.0
# spec_commit: bcf90e2b5364d07ec9e1d92546b2d04df6031133
<digest> <case name>
```

That file is **committed**, which is the whole point: the gate then needs
neither node nor the network, and
`python3 spec/check_baseline.py --style compressed` is a plain offline ratchet
like the expanded one.

Every header is **required**, and each is checked before a single case is
scored: `style` must be the style being scored, `dart_sass` must equal
`BASELINE_COMPRESSED.json`'s, `spec_commit` must equal `SPEC_VERSION.txt`'s,
`cases` must be a number equal to the number of digest lines, and
`reference_errors` must be a number. A header that is merely *checked when
present* is not a guard -- deleting the line would turn it off -- so a missing
one fails exactly like a wrong one. `run_spec.py` enforces the `style` header
itself as well, since it is usable directly with `--expect-file`.

Regenerate it only when one of those pins moves -- the diff then reads as
exactly which compressed outputs changed:

```sh
# via npx (one node start per case; slow but needs nothing installed)
python3 spec/gen_compressed.py --jobs 10

# against a local dart-sass of the pinned version (much faster)
DART_SASS=/path/to/sass-wrapper python3 spec/gen_compressed.py --jobs 10
```

The generator reads the pinned version from the baselines and **refuses to
write a manifest from any other one**; `spec/dartsass.sh` honours
`DART_SASS_VERSION`, so the default path is `npx sass@<pin>` rather than
whatever npx resolves today. Moving the pin is therefore explicit:
`--allow-version-mismatch`, and bump `dart_sass` in both baselines in the same
commit.

A case with no manifest entry is `SKIP`ped, never failed -- a gap in the oracle
must not read as a sasso regression. That choice has a cost, and the ratchet
pays it in three places:

1. the manifest's own `cases:` header must match the number of digest lines;
2. **`attempted` may not fall below the baseline's** -- without this, deleting
   exactly the failing digests leaves `passing` untouched while those cases stop
   being scored (`[measured]` dropping 5 failing entries gives `delta +0` and a
   pass% that *rises* to 88.26%);
3. **the manifest must cover every case the run was eligible to score.** Every
   eligible non-error case with no digest is counted as a `no-reference-digest`
   SKIP, and the only ones allowed to be missing are the ones the reference
   compiler could not compile, which the manifest records in
   `reference_errors:`. So the coverage check is an equality.

The third is not implied by the second. If the eligible set *grows* -- a skip
tag retired, a case that stops being an error spec, a suite that adds cases --
`attempted` lands back exactly where the baseline expects it while the new cases
are not scored in this style at all. `[measured]` on a synthesised run of that
shape the previous code printed `ratchet OK` and read the gap as **+5 passing**.

Error specs are excluded from the manifest entirely: their verdict is the exit
status, which is style-independent, so the compressed run scores them exactly as
the expanded one does.

### Triaging a compressed FAIL

The manifest holds digests, not text, so turn one back into a diff with:

```sh
SASS_BIN=target/release/sasso DART_SASS=spec/dartsass.sh \
    python3 spec/gen_compressed.py --show 'core_functions/color/adjust/lab:a/above_max'
```

which prints the reference CSS and ours side by side.

## Ratchet plan

1. **Commit a baseline.** After the first real run, record the pass-count
   (PASS + ERROR_EXPECTED of attempted) as the floor.
2. **Never regress.** CI fails if a change drops below the baseline. The
   runner's non-zero exit on FAIL already enforces "no new failures."
3. **Raise the floor.** Each feature that lands -> re-run -> bump the committed
   baseline up. The number only goes up.
4. **Widen scope deliberately.** As `@use`/`@forward`/`@extend`/`.sass` get
   built, drop the matching skip tag (`--no-skip <tag>`), converting thousands
   of SKIPs into attempted cases; pass% of *total* climbs in steps.
5. **Track two numbers.** "PASS% of attempted" = correctness within current
   scope; "PASS% of total" = progress toward 100% of sass-spec. Report both.
