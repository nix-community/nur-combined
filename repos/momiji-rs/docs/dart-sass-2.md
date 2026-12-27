# What a Dart Sass 2.x upgrade would change

Sasso targets **Dart Sass 1.109.0**. Switching the default to 2.x can break
a build or silently change a value in otherwise valid CSS. The most
consequential example in our sample is Bootstrap 5.3.8. Its pinned entry
compiles with sasso and Dart Sass 1.109.0 but fails with Dart Sass 2.3.0.

## Framework checks

Measured on 2026-12-24 using Linux x86-64 release builds. Each row uses the
entry point, commit and load paths in the [benchmark manifest](../bench/real-world/projects.json).
These results apply to those revisions only. The last three columns compare
**Dart Sass 2.3.0 against Dart Sass 1.109.0**. A match means identical bytes.

| Project | Revision | Expanded CSS | Compressed CSS | External source maps |
|---|---|---|---|---|
| Bootstrap | `d35950ef24` | Compile error | Compile error | No output |
| Bulma | `741da22368` | Different | Match | Both match |
| GOV.UK Frontend | `cfd2224301` | Match | Match | Both match |
| reveal.js | `a3b9406956` | Different | Match | Both match |
| Font Awesome | `70fb2dd154` | Different | Different | Compressed differs |

Bootstrap evaluates `red(#0d6efd) > 0`. The old channel getter is gone in
2.x, so the comparison fails. The first differences in the other projects
were spaces around a slash in Bulma's `aspect-ratio`, reveal.js's `grid-area`
and Font Awesome's `content` and `@supports`. A byte difference alone does
not establish a rendering change.

Against **1.109.0**, sasso matched 5/5 expanded stylesheets, 4/5 compressed
stylesheets and 8/10 external maps. Bootstrap differed in the compressed
license comment and in both maps.

To repeat, run each compiler from the project root with `--quiet`,
`--style=expanded` or `--style=compressed`, and the manifest's load paths.
Compare stdout for `--no-source-map <entry>`. Separately compare
`out.css.map` for `--source-map <entry> out.css` using the same output path.

## Language and API impact

- **Arithmetic.** Given `$x: 6/2; a {b: $x}`, the 1.109.0 CLI emits
  `b: 3` and 2.3.0 emits `b: 6 / 2`. Use `math.div(6, 2)` for division.
  Calculations have their own arithmetic rules. Check the parser,
  evaluator and both serializers together.
- **Color.** Migrate legacy getters to `color.channel()` with an explicit
  space where needed. A call such as `lighten(#123, 10%)` passes through
  as CSS in 2.3.0. A successful build can therefore leave a browser with
  a value it cannot use.
- **Modules and resolution.** String calls to `meta.call()` fail in 2.x.
  Use a function reference from `meta.get-function()`. Audit imports that
  rely on the process working directory. Dart Sass 2.x requires an
  explicit load path for that fallback. Test the CLI and custom importers.
- **Bindings.** Rust, Wasm, Node and C share the compiler. A language change
  affects all four. Separately, Dart Sass removed the legacy JS API and
  default ESM export and changed `SassColor` semantics. Sasso's JS entry
  points currently offer default exports. Review the JS compatibility
  promise and TypeScript declarations before changing those exports.
  Dart Sass's version does not dictate sasso's package version.

See the [Dart Sass changelog](https://github.com/sass/dart-sass/blob/2.3.0/CHANGELOG.md)
for the full 2.0–2.3 changes, including selector errors and CSS `random()`.

## The 2.x rules in sasso

The CLI flag `--experimental-dart-sass-2` compiles under the 2.x rules
implemented so far. It is left out of `--help`, has no stability promise and
does not change the 1.x default. The Rust switch behind it is hidden, and the
Wasm, Node and C bindings do not expose it.

It covers one area, **slash-separated lists**. Outside a calculation, `/`
separates list elements, binding tighter than a comma and looser than a space.
So `$x: 6/2` is a list, `1 + 2/3 + 4` is `3 / 7`, and `rgb(1 2 3 / $a)` takes
an alpha. `calc()`, `min()`, `round()` and the other calculation functions
still divide.

Known gaps in that area, measured against 2.3.0 on 2026-12-26:

- `list.slash()` does not raise the new `list-slash` deprecation warning.
- In the indented syntax, a line ending in `/` still continues onto the next
  one. Dart Sass 2.3.0 reports `Expected expression.` outside brackets.
- Some errors have different text or point elsewhere. For example,
  `$x: 6/2; a {b: $x * 2}` says `Undefined operation "6 / 2 * 2".` where
  2.3.0 says `Undefined operation "(6 / 2) * 2".`
- Compressed `@media (1/2 < width)` and `@supports (a: 1/2)` print `1/2`
  where 2.3.0 prints `1 / 2`. The cause predates the flag: 1.x also drops the
  space in `@supports (a: (1, 2))`.

## Measuring progress

With `--experimental-dart-sass-2`, sasso passes **13,928/14,235** cases of the
2.x suite at `281a59e7` (2026-12-26). Without it the count is 13,347. The flag
gained 581 cases and lost none. Color failures fell from 562 to 50, and no
failing case has "slash" in its name any more. The 307 that remain are mostly
selector combinator errors, `@extend` into `:is()`, removed color functions
and `!global` declarations.

The rest of this section records the state before the flag existed.

The same sasso binary passed **14,505/14,505** expanded cases at
[`bcf90e2b`](https://github.com/sass/sass-spec/commit/bcf90e2b5364d07ec9e1d92546b2d04df6031133)
and **13,347/14,235** at
[`281a59e7`](https://github.com/sass/sass-spec/commit/281a59e76822af1a79883e060eeebbe56d91afdb).
The suites have different case sets. Of the 888 failures on the latter,
716 previously passed under the same name and 172 had no matching name
in the 1.x suite. The color family accounts for 562 failures. Fixing
missing channels in 1.x also recovered 142 cases here without regressions.

**Why slash lists came first.** On 2026-12-24, we copied the 2.x suite to a temporary directory and replaced only
`spec/core_functions/color/_utils.scss` with its 1.x version. The helper
uses `list.slash()` in six places where the 2.x version uses literal `/`.
Of 6,258 color cases, 428 changed from failing to passing and none regressed.
This diagnostic explains 76% of the color failures and leaves 134 to
investigate. The official counts above use the unmodified suite.

### Reproduce the weekly comparison

Run `cargo build --release` and `python3 spec/canary.py` from the repository
root. The [weekly job](../.github/workflows/spec-canary.yml) measures the
fixed 2.3.0 snapshot and, when different, upstream HEAD. The script fetches
into a temporary checkout and leaves the 1.x suite and both ratchets intact.
It passes `--experimental-dart-sass-2` and scores only expanded output. The
reference count of 13,928 is the 2026-12-26 sasso run on the fixed snapshot.

Download the `sass-spec-canary` artifact to compare the same case set across
runs with `python3 spec/regress.py before/results-v2.json after/results-v2.json`.
The optional `results-upstream.json` tracks changes in the upstream case set.
A failing case is informational. A failed build or an unreadable report fails
the scheduled job.
