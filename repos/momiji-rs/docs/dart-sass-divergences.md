# Known divergences from dart-sass

sasso aims for byte-for-byte parity with dart-sass. This file lists every
divergence we currently know about, so that "99.9% compatible" has a checkable
meaning rather than being a number without a denominator.

**Current target is Dart Sass 1.109.0.** Earlier measurements below use
1.104.1 unless a row identifies another release. The Lichess figures are
from the earlier pin.

## Differences measured on 2026-12-24

| Check | Result |
|---|---|
| Native Dart Sass 1.109.0 and sasso against sass-spec `bcf90e2b` | All attempted expanded cases pass. Both styles differ from the reference CLI on two indented custom properties. Sasso drops a trailing space or tab, matching the suite's expanded fixtures. See [the full counts](../spec/REPORT.md). |
| `meta.function-exists("$")` with a function named `\$` | Both return false. Dart Sass 1.109.0 emits a `meta-escape` warning. Sasso accepts the deprecation ID but does not emit this warning. |
| `--fatal-deprecation=1.107.0,-import` | Dart Sass accepts exclusions. Sasso does not implement this CLI flag. |
| `meta.inspect(color.hwb(0, 150%, -20%))` | The native 1.109.0 CLI writes `115.38461538461537%` for whiteness inside the inspected string. Sasso rounds it to `115.3846153846%`. Direct CSS output agrees. |
| Tight `+`/`-` in calculation functions (2026-12-26, also against 2.3.0) | Dart Sass checks the spacing once the function is resolved. It rejects `min(1+2, 4)` and `pow(1+2, 2)`, and accepts `calc(min(1+2))` when a user `@function` replaces `min`. Sasso checks only while parsing inside `calc()`, so it compiles the first two and rejects the last. |
| An undefined function whose name needs an escape, `a { b: \31 b(4) }` or a private-use name before `(` (npm CLI, 2026-12-26) | Dart Sass 1.109.0 writes the decoded name (`1b(4)`) and `\e000(1)`. Sasso keeps `\31 b(4)` and writes `\e000 (1)`. |
| `meta.variable-exists("_\\31 ")` with `$_1` defined (npm CLI, 2026-12-26) | Dart Sass 1.109.0 returns false for this non-canonical spelling. Sasso returns true. |
| `a { b: r\65 d }` (npm CLI, 2026-12-26) | Dart Sass 1.109.0 keeps the escaped identifier. Sasso reads it as the color and writes `red`. |
| A load loop that comes back to a file other than the entry (npm CLI, 2026-12-27) | Dart Sass 1.109.0 labels two spans, `new load` and `original load`. Sasso shows the new load only. For a loop through `meta.load-css`, Dart Sass also names the file (`Module loop: t8.scss is already being loaded.`) where sasso says `this module`. |
| Five pinned framework entry points | All five expanded outputs matched. Bootstrap's compressed comment indentation and both external maps still differ. See [the framework comparison](dart-sass-2.md). |

## Earlier measurements

Last verified in bulk: 2026-09-17; a row added or re-measured after that carries
its own date, and the bulk date is not a claim about it. The ones that need
design work or affect compiled output are tracked as issues
([#63](https://github.com/momiji-rs/sasso/issues/63),
[#66](https://github.com/momiji-rs/sasso/issues/66),
[#148](https://github.com/momiji-rs/sasso/issues/148),
[#215](https://github.com/momiji-rs/sasso/issues/215),
[#220](https://github.com/momiji-rs/sasso/issues/220),
[#224](https://github.com/momiji-rs/sasso/issues/224),
[#225](https://github.com/momiji-rs/sasso/issues/225),
[#230](https://github.com/momiji-rs/sasso/issues/230),
[#231](https://github.com/momiji-rs/sasso/issues/231),
[#232](https://github.com/momiji-rs/sasso/issues/232),
[#233](https://github.com/momiji-rs/sasso/issues/233),
[#234](https://github.com/momiji-rs/sasso/issues/234),
[#235](https://github.com/momiji-rs/sasso/issues/235),
[#240](https://github.com/momiji-rs/sasso/issues/240),
[#241](https://github.com/momiji-rs/sasso/issues/241)); the rest live here, and
are fixed as they come up.

**#62, #64, #139 and #147 have closed** — the built-in module member table, the
unrecognized-named-argument rule, the type-error prefix and spelling, and the
passed-twice rule. What each left behind is listed below against the issue that
now owns it, rather than against the closed one.

## Where we stand

| measurement | result |
|---|---|
| [sass-spec](https://github.com/sass/sass-spec) suite | **14,505 / 14,505 attempted (100%)**, ratcheted in CI — 99.94% of all 14,513, the other 8 being cases tagged `:todo` for dart-sass itself |
| Lichess (lila) corpus, 148 entry points, `--style=expanded` | **147 / 148 byte-identical** |
| the same corpus, `--style=compressed` | **147 / 148 byte-identical** |
| the same corpus, source maps (`--embed-sources`) | **148 / 148 byte-identical** |

The one differing file in both styles is `learn.css`; see
[Deliberately not followed](#deliberately-not-followed).

## How to reproduce a row

```sh
# Pin the oracle: a bare `sass` on PATH is whatever is installed, and a future
# release would silently change every comparison below.
npm install sass@1.109.0 --prefix /tmp/dart1109
DART=/tmp/dart1109/node_modules/.bin/sass

printf '@use "sass:color";\n.a { b: %s; }\n' '<expression>' > t.scss
"$DART" --no-source-map t.scss
sasso   --no-source-map t.scss
```

`tests/parity.rs` runs every expectation in this repo against a real dart-sass
binary when `SASSO_PARITY=1 SASS_BIN=<path>` is set, so an expectation cannot
silently drift away from the reference.

### Which dart-sass 1.104.1?

There are two, and they do not agree about everything. `npm install sass` gives
the **dart2js** build; the GitHub release archives, `brew install sass` and the
standalone installers give the **native** one. Every measurement in this repo
is taken against the npm build, which is what the snippet above pins — so where
the two differ, a row here describes the dart2js answer unless it says
otherwise.

Swept on 2026-09-24 over **22 commands in two groups**, because output that
contains a clock cannot be compared the same way as output that does not.

**Group 1 — 19 commands, compared by exact equality.** Compile to stdout, parse
error, eval error, missing dependency, `@warn`, `@debug`, color output,
`math.div`, `--style=compressed`, `--indented`, `--help`, a bad flag, a bad
pair, a missing file, source maps, `--embed-sources`, `--quiet`, `--stdin`,
`--version`. **Three differ, from two causes:**

| | native | dart2js (npm) |
|---|---|---|
| `--version` | `1.104.1` | `1.104.1 compiled with dart2js 3.13.3` |
| a file it cannot read | `Error reading x.scss: Cannot open file.` | `Error reading x.scss: no such file or directory.` |

(Two of the three are the same cause: `a:b:c:d` and a plainly missing file both
fail to open something.) The second row is dart2js surfacing Node's `errno`
string where the VM prints Dart's own `FileSystemException` message. **sasso
matches the native build** there, on both front ends — so a comparison against
the npm build reads as a divergence and is not one:

```
  dart native    Error reading no-such.scss: Cannot open file.
  dart npm       Error reading no-such.scss: no such file or directory.
  sasso binary   Error reading no-such.scss: Cannot open file.
  sasso npm      Error reading no-such.scss: Cannot open file.
```

**Group 2 — the 3 `--update` commands**, kept separate because the one that
narrates prints a clock, and no by-equality sweep can include that: the two
runs happen at different instants, so the line always differs. Compared with
any stamp masked to `[STAMP]`, and the stamp's own shape reported separately:

```
  --update (writes a file)   same once masked   native [NNNN-NN-NN NN:NN:NN]
                                                npm    [NNNN-NN-NN NN:NN]
  --update --quiet           same               no output at all
  --update (to stdout)       same               refused, identically
```

Only the first actually carries a stamp, for two different reasons worth
knowing before reproducing this: `--quiet` suppresses the narration outright,
and `--update` to stdout is refused by both builds with `--update is not
allowed when printing to stdout.` (Narration is an `--update`/`--watch`
behaviour in the first place — a plain compile to a file prints nothing.)

So the **third** cause, and the only one that ever affected compiled-adjacent
output: dart-sass truncates `DateTime.now().toString()` by a fixed seven
characters — right for the VM's six microsecond digits, one field too many for
dart2js's three. sasso had matched the truncation; it prints
`[YYYY-MM-DD HH:MM:SS]` now, like the native build
([#190](https://github.com/momiji-rs/sasso/issues/190)). `--watch` narrates
through the same code path and is not separately swept because it does not
terminate.

Reproduction trap, since it produced a wrong answer the first time: give each
binary its **own** directory. `--update` narrates only when it actually writes,
so a shared directory lets the first run satisfy the second, which then prints
nothing and looks like a difference.

Everything else in both groups was byte-identical, so the npm build remains a
sound oracle for output — just not for I/O error text, the version banner, or
the timestamp.

---

## 1. Compiled output

These change the bytes a build emits. All of them are absent from the Lichess
corpus, which is why it still measures 147/148.

### 1.1 A literal property inside a custom `@function --foo()` is not evaluated

```scss
@function --foo() { q: 1 + 2; }
// dart:  q: 3;
// sasso: q: 1 + 2;
```

dart parses the body of a custom-property-named function as SassScript, with
exactly one exception: a declaration whose plain name is `result` (case-
insensitively) is kept verbatim, because that is the function's return value.
`result: 1 + 2` is `result: 1 + 2` in both, and `#{result}: 1 + 2` — which has
no plain name — is `result: 3` in both. It is every OTHER property that
diverges.

### 1.2 A degenerate calculation inside `@supports` is evaluated instead of preserved

```scss
@supports (a: lab(calc(infinity) 1 2)) { a { b: c } }
// dart:  @supports (a: lab(calc(infinity) 1 2))
// sasso: @supports (a: lab(100% 1 2))
```

### 1.3 `meta.call()` with an unknown name compiles instead of erroring ([#63](https://github.com/momiji-rs/sasso/issues/63))

```scss
@use "sass:meta";
.a { b: meta.call("nope"); }
// dart:  Error: () isn't a valid CSS value.
// sasso: emits `nope()` into the CSS, no error
```

### 1.4 `@charset`'s argument is interpolated instead of taken literally

```scss
@charset "#{$nope}";
// dart:  compiles — the argument is a plain string, never interpolated
// sasso: Error: Undefined variable.
```

dart reads it with `string()`, not `interpolatedString()`, so `#{` inside the
quotes is ordinary text in **both** syntaxes; the value is discarded either way,
because the output's own `@charset` is re-derived from its content. sasso parses
it as an interpolated string, which turns a body dart never evaluates into an
error — `Interpolation isn't allowed in plain CSS.` in a `.css` file, and
whatever the expression itself raises in a `.scss` one. Measured 2026-09-21.

### 1.5 `string.split` rejects a unit on `$limit` that dart ignores ([#235](https://github.com/momiji-rs/sasso/issues/235))

```scss
@use "sass:string";
.a { b: string.split("a-b-c", "-", 2px); }
// dart:  b: ["a", "b", "c"];
// sasso: Error: $limit: 2 is not an int.
```

dart never looks at the unit: `1px` limits to one split and `2px` to two, like
the unitless numbers. sasso folds a unit check into its integer check, so a
stylesheet dart compiles fails — and the two errors that *should* fire report
the wrong thing, because the clause that would have shown the unit is the one
that should not be there (`1.5px` is `$limit: 1.5px is not an int.` in dart and
`1.5` in sasso; `0px` is `Must be 1 or greater, was 0.` in dart). Measured
2026-09-29.

### 1.6 The legacy `if()` is not a first-class function ([#240](https://github.com/momiji-rs/sasso/issues/240))

```scss
@use "sass:meta";
.a { b: meta.function-exists("if"); }
// dart:  b: true;
// sasso: b: false;
```

`if` takes unevaluated arguments and is special-cased in the evaluator, and that
special case is invisible to the name resolver: `meta.get-function("if")` cannot
find it, so `meta.call(meta.get-function("if"), true, 1, 2)` fails the compile
where dart answers `1`. The predicate is the part that changes output, since it
is normally read by an `@if`. Measured 2026-09-29.

### 1.7 A function or mixin reference inside a list or interpolation is emitted, not rejected ([#241](https://github.com/momiji-rs/sasso/issues/241))

```scss
@use "sass:meta";
.a { b: #{meta.get-function("rgb")}; }
// dart:  Error: get-function("rgb") isn't a valid CSS value.
// sasso: b: get-function("rgb");
```

The check exists for the whole value (`b: meta.get-function("rgb")` errors on
both) but nothing walks into a list, a bracketed list or an interpolation looking
for one, where the equivalent map check recurses. Eight shapes emit a meaningless
property value — or, through an interpolated property name, a meaningless
property. Measured 2026-09-29.

### 1.8 Variable views across forwards and legacy imports

Measured on 2026-12-11 with the Dart Sass 1.104.1 CLI in expanded and compressed mode, with and without an external source map.

| Input | Dart Sass 1.104.1 | sasso |
|---|---|---|
| Star both `sass:math` and a facade that forwards it and declares its own `$pi: 7` | Both views have one writing module. Reads use the first star's value. A global write reports an immutable built-in. | Treats the two views as ambiguous. |
| Forward two facades that expose the same original variable, where one facade declares a local read shadow | Accepts the combined forward | Rejects it as a duplicate variable |
| Import a facade with `@import`, then assign to the original module's variable | A bare read in the importer sees the new value | Reads the snapshot taken at import |
| Declare a variable before the first legacy import of a same-named forward, then emit its value | The CSS and source map use the forwarded definition | The CSS uses the forwarded definition and the map points to the earlier local declaration |
| Configure a module's starred variable with a non-null value using `@use … with` or `@forward … with` | Maps the value to the configuring expression | Emits the configured CSS with the value's mapping segment omitted |

### 1.9 Indentation in preserved comments in compressed CSS

On the pinned Bootstrap entry (`d35950e`), sasso 0.22.3 keeps two extra spaces
on each of four lines of the license comment. On Nextcloud (`4d3b85a`), it
keeps one extra space on three lines in each of three license comments.
Everything after aligning those comment bytes matches the Dart Sass 1.104.1
CLI. Expanded CSS matches on both entries. Measured on 2026-12-11.
[Framework entries and CSS hashes](../bench/releases/0.22.3/frameworks.md)

### 1.10 Line breaks in at-rules, custom properties and preserved comments

Measured on 2026-12-24 with Dart Sass 1.104.1 and the sasso CLI using
`--embed-source-map`. Inputs use `\n` for a newline. Each case also differed
on master (`0a3e8d2`) before the USWDS fix.

| Style and input | Dart Sass | sasso |
|---|---|---|
| Compressed `@foo a\nb;` | Emits `@foo a\nb` with mappings `AAAA;AAAA` | Same CSS with mappings `AAAA` |
| Expanded `@foo a\n\nb;` | Collapses the two line breaks to one | Keeps both line breaks |
| Expanded `.x {\n  --v:\n    1px\n \n    2px;\n}` | Leaves an empty line between the values | Joins the space to the indentation before `2px` |
| Compressed `/*!a\n \n*/` | Removes the space and emits mappings `AAAA;;AAAA` | Keeps the space and emits mappings `AAAA;AAAA;AAAA` |

### 1.11 Comments around nested or imported module loads

Measured 2026-12-26 against dart-sass 1.109.0.

- `.l {@include meta.load-css("x")}` puts a top-level comment of `x` at the
  top level. dart-sass nests it: `.l { /* c */ }`.
- `@import "lib"`, where `lib` starts with `/* c */` and then loads a module
  with CSS for the first time, keeps the comment. dart-sass drops it. The
  same can happen to a stylesheet reached through `meta.load()`.

## 2. Values and built-in semantics

A wrong value, or a missing error, rather than a wrong message.

| input | dart-sass 1.104.1 | sasso |
|---|---|---|
| `rgb(1, 2, 3, $nope: 4)` ([#220](https://github.com/momiji-rs/sasso/issues/220)) | `No parameter named $nope.` | returns `rgb(1, 2, 3)`. Every other built-in rejects the name since #62; these six are overloaded — `rgb`, `rgba`, `hsl`, `hsla`, `color.hwb`, `color.alpha` — and dart chooses an overload before verifying, so `rgb(1, 2, 3, $channels: 1)` is `No parameter named $channels.` while `rgb($red: 1, $green: 2, $blue: 3, $channels: 1)` is `No parameters named $red, $green or $blue.`. The same applies to the passed-twice rule: `rgb(1, 2, 3, $red: 9)` still compiles. Re-measured 2026-09-29 |
| `meta.function-exists("rgb", $module: "m")`, `m` being any module ([#148](https://github.com/momiji-rs/sasso/issues/148)) | `true` — a name the module does not have still resolves against the *global* built-ins, in a user module and a built-in one alike (`quote` with `$module: "color"` is `true` too) | `false`. A module-only member (`channel`) and a user global (`local`) are `false` in both, so it is the globals table specifically. Measured 2026-09-19 |
| `meta.function-exists("unique_id")` ([#148](https://github.com/momiji-rs/sasso/issues/148)) | `false` — dart matches a *built-in* name against the string exactly as given | `true`. sasso normalizes `_` to `-` for the built-in half as well as the user half; dart normalizes only the user half, where both spellings do resolve in both. Adjacent: a user `@function my_under` captured by `meta.get-function("my_under")` inspects as `get-function("my-under")` in dart (the callable's own name) and `get-function("my_under")` in sasso. Measured 2026-09-19 |
| A module uses `@forward "source"` to export `$x: 3` and declares `@function read() { @return $x; }`. An entry calls `barrel.read()`. | `Undefined variable.` at the function's `$x` | The function returns `3`. Measured 2026-12-10 with dart-sass 1.104.1 and sasso 7c0ea8e. |
| `meta.inspect(33.333333333333336%)` | `33.333333333333336%` | `33.3333333333%` |
| `meta.inspect(color.hwb(0, calc(-infinity * 1%), 40%, 0.5))` | `hwb(0 calc(-infinity)% 40% / 0.5)` | `hwb(0 -Infinity% 40% / 0.5)` |
| `color.change(red, $red: calc(NaN))` | `hsl(0, 0%, 0%)` | `black` |
| `color.change(red, $saturation: calc(infinity))` | `hsl(0, 0%, 0%)` | `hsl(0, calc(infinity * 1%), 50%)` |

The first row has the widest blast radius: an unknown **named** argument is
silently ignored by every built-in, so a typo in an argument name compiles
instead of erroring. Fixing it needs a required-vs-optional split for all 48
built-in parameter lists, because dart's precedence is "a required parameter
still unbound wins with `Missing argument`" while an unbound *optional*
parameter does **not** suppress the unknown-name error.

The `meta.inspect` precision row is wide in a different way: it is every
fractional number under `inspect`, and `inspect` output appears throughout the
sass-spec expectations.

### The comma form of `color.hwb()` reports three diagnostics differently

The space form matches; only the legacy comma form diverges, and it does so in
three distinct ways, so each is given its own input:

```scss
color.hwb((1 2), 10%, 20%)
// dart:  Expected hue channel to be a number, was (1 2).
// sasso: $channels: Expected hue channel to be a number, was (1 2).

color.hwb(0, 10%, 20%, (1 2))
// dart:  (1 2) is not a number.
// sasso: $alpha: (1 2) is not a number.

color.hwb(0, 10%)
// dart:  Only 1 argument allowed, but 2 were passed.
// sasso: $channels: The hwb color space has 3 channels but (0 / 10%) has 1.
```

The third is not a wording difference: with two arguments dart binds the call
to the *modern* single-`$channels` overload and reports its arity, where sasso
stays on the comma form and complains about the channel count.

## 3. Diagnostics

Message text or span geometry. The compiler accepts and rejects the same
programs; only what it prints differs.

| input | dart-sass 1.104.1 | sasso |
|---|---|---|
| `@use "dep"` beside both `_dep.scss` and `_dep.sass` | Reports an ambiguous import and lists both candidates | Reports a missing stylesheet. Measured on 2026-12-15 with Dart Sass 1.104.1 `compile()` and the Rust and Wasm CLIs. Removing either candidate resolves the import. |
| Two distinct starred variables are ambiguous on read, write, or inspection | Labels the use site and both imports | Reports the ambiguity at the use site. Measured in both CLI output styles on 2026-12-11. |
| `ns.$member: value !global` with an unknown namespace | Rejects the flag at parse time | Reports the unknown namespace during evaluation. Measured with Dart Sass 1.104.1 on 2026-12-11. |
| a stray `}` after a complete rule | `unmatched "}".` | `unexpected "}"` |
| `@function f($x) { @return $x; } a { v: f(6 / 2); }` | emits `v: 3` and a `[slash-div]` warning at `6 / 2` | emits the same CSS with empty stderr. Measured with the 1.104.1 CLI in expanded and compressed mode on 2026-12-10 |
| `@use "a" as *; @use "b" as *; p { x: f(); }` with a public `f()` in both modules | labels both `@use` declarations `includes function` and the call `function use` | reports the same ambiguity and root stack frame, with a single caret at the start of the call. Measured with the 1.104.1 CLI in expanded and compressed mode on 2026-12-10 |
| `red(#abcdef, 1)` | `Only 1 argument allowed, but 2 were passed.` | the same error, preceded by a `[global-builtin]` deprecation warning |
| `@mixin m($x )` included with no argument | `Missing argument $x .` — dart takes the name from the parameter's own span text, which swallowed the trailing space | `Missing argument $x.` |
| `@include api.p-bad` after `api` forwards `"impl" as p-*`, where `@mixin bad { output: $missing; }` fails | names the frame in `_impl.scss` `bad()` | names that frame `p-bad()`. The file, position and error text agree. Measured in both CLI output styles on 2026-12-10 at 2fd835e. |
| `@include m.x {}` on line 1, where `@mixin x {}` is on line 10 of `_m.scss` | aligns both source gutters to the two-digit declaration line number | uses a one-digit gutter for the invocation and a two-digit gutter for the declaration. Measured in both CLI output styles on 2026-12-10 at 2fd835e. |
| `@use "a" as *; @use "b" as *; @include x;` with a public mixin `x` in both modules | labels the include `mixin use` and both `@use` declarations `includes mixin` | underlines the entire include and prints the same ambiguity message and stack frame, with no labels for the imports or invocation. Measured in both CLI output styles on 2026-12-10 at 2fd835e. |
| `map.get(1, a)` ([#230](https://github.com/momiji-rs/sasso/issues/230)) | `$map: 1 is not a map.` | `` $map: 1 is not a map for `map-get`. `` — a suffix dart never writes, naming the global spelling even for a module call. Seven members; `map.merge`/`remove`/`deep-merge` go through the sibling helper and already match. Measured 2026-09-29 |
| `color.to-gamut(red, $method: 1)` ([#231](https://github.com/momiji-rs/sasso/issues/231)) | `$method: 1 is not a string.` | `$method: 1 must be either clip or local-minde.` — the enum is checked before the type, so a non-string never reaches a type error; an unknown string is `Unknown gamut map method "nope".` in dart. Measured 2026-09-29 |
| `invert(1, "x")` ([#232](https://github.com/momiji-rs/sasso/issues/232)) | `$weight: "x" is not a number.` | `Only one argument may be passed to the plain-CSS invert() function.` — the overload check fires before `$weight` is read. A numeric second argument already agrees. Measured 2026-09-29 |
| `@include m(((1 2): 3)...)` ([#233](https://github.com/momiji-rs/sasso/issues/233)) | `Variable keyword argument map must have string keys.` then `(1 2) is not a string in (1 2: 3).` | `(1 2) is not a string in $args.` — one line, and `$args` where dart names the map. The legacy `if()` splat is a second copy of the rule, which writes dart's first line and drops the ` in <map>` clause from the second. Measured 2026-09-29 |
| `calc(1 + true)` ([#234](https://github.com/momiji-rs/sasso/issues/234)) | `This expression can't be used in a calculation.` | `Value true can't be used in a calculation.` — dart names no value at all and lets the caret point at the expression; sasso carries an older wording, in two copies, only one of which spells a list dart's way. Measured 2026-09-29 |
| `math.max(1px, 2em)` ([#234](https://github.com/momiji-rs/sasso/issues/234)) | `1px and 2em have incompatible units.` | `1px and 2em are incompatible.` — and `math.clamp(1px, 2em, 3px)` is `$number: 2em and $min: 1px have incompatible units.` in dart, which also names both parameters and puts them the other way round. The binary-operator spelling (`1px + 2em`) already matches. Measured 2026-09-29 |
| `@mixin --a { b: c }` in a `.css` file | `This at-rule isn't allowed in plain CSS.`, spanning `@mixin --a` | `Sass @mixin names beginning with -- are forbidden for forward-compatibility with plain CSS mixins.` — the message for the SCSS spelling, and a one-column caret. dart carves `--` out for `@function` but not for `@mixin`, so plain CSS has custom functions and no custom mixins. Measured 2026-09-21 |
| `a { b: if(media(x, 2, 3) }` | `expected ":".` at the `}` — once dart has read a raw token it requires a clause, and only a `,` sends it back to the legacy `if($c, $t, $f)` grammar | `expected ")"` at the same position — sasso attempts the modern grammar, and on ANY error rewinds and lets the legacy argument parse report instead. Plain-CSS interpolation errors are exempted (they can never be recovered by another grammar), so the divergence is confined to messages a retry can plausibly improve. Measured 2026-09-22 |
| `a { b: #{1 +} }` in a `.css` file | `Expected expression.`, at the `}` | `Operators aren't allowed in plain CSS.`, at the `+` — sasso's plain-CSS expression parser names the operator instead of the expression the operand needed. Measured 2026-09-21 |
| `a { b: #{$x} }` in a `.css` file | `Sass variables aren't allowed in plain CSS.`, spanning `$x` | the same message with a one-column caret. The interpolation error around it spans exactly as dart's does; this one is the operand inside it. Measured 2026-09-21 |

The two below are classes rather than single inputs, so each gets its own
example.

### Two-span messages ([#66](https://github.com/momiji-rs/sasso/issues/66))

sasso *does* have the two-frame renderer — a user-defined callable's arity error
draws the declaration and the invocation exactly as dart does. Two shapes do not
use it.

**A labelled second span on the same line.** dart marks the two halves of the
parent-selector error separately; sasso draws one unlabelled span:

```scss
p > { &.x { a: b } }
```

```
dart-sass 1.104.1:                          sasso:
Error: Selector "p >" can't be used …       Error: Selector "p >" can't be used …
  ╷                                           ╷
1 │ p > { &.x { a: b } }                     1 │ p > { &.x { a: b } }
  │ ^^^ outer selector                         │ ^^^
  │       ━ parent selector                    ╵
  ╵
```

**A declaration frame in another file, for a BUILT-IN.** dart shows where the
built-in is declared; sasso prints only the invocation, because it has no source
text for `sass:color` to point at:

```scss
@use "sass:color";
.a { b: color.lighten(#abcdef); }
```

```
dart-sass 1.104.1:
Error: Missing argument $amount.
  ┌──> t.scss
2 │ .a { b: color.lighten(#abcdef); }
  │         ^^^^^^^^^^^^^^^^^^^^^^ invocation
  ╵
  ┌──> sass:color
1 │ @function lighten($color, $amount) {
  │           ━━━━━━━━━━━━━━━━━━━━━━━━ declaration
  ╵

sasso: the first frame only.
```

The message text itself matches (#56, #58); re-measured 2026-09-19, when
`lighten` became a real `sass:color` member that reports its arity (#65) rather
than an undefined function.

### A multi-line span in a CRLF `.sass` file is one column long

Every `.sass` span that crosses a line ending is one byte short per CRLF,
because the transpiler normalises `\r\n` before the spans are taken. It is only
visible where a span covers more than one line:

```sass
@mixin m($a, $b)
  x: $a

.a
  @include m(1,
    2,
    3)
```

Saved with CRLF endings, the invocation's closing marker lands a column late:

```
dart-sass 1.104.1:        sasso:
    │ └─── invocation         │ └────^ invocation
```

With LF endings the same file matches exactly.

## 4. Module member enumeration

The members a module declares, and those it forwards from user modules, are
listed in dart's order (#64 and #202 for the built-in modules, #209 for user
modules). What is still missing is a built-in module's members reached through a
user module's `@forward`. They resolve when used, but `meta.module-*` does not
list them. With `_other.scss` holding `@forward "sass:math" show $pi, div; $z: 9;`:

| input | dart-sass 1.104.1 | sasso |
|---|---|---|
| `map.keys(meta.module-variables("other"))` | `"pi", "z"` | `"z"` |
| `map.keys(meta.module-functions("other"))` | `"div"` | none |

Measured 2026-12-24.

dart's eager `Two forwarded modules both define a function named length.` check
needs the same table and is
[#205](https://github.com/momiji-rs/sasso/issues/205).

## Deliberately not followed

- **A nested `!global` write to an ambiguous starred variable.** The Dart Sass 1.104.1 CLI exits 255 with an internal exception before evaluating the right-hand side. Sasso evaluates it, then reports the ambiguity as a compile error with exit 65. Measured with a warning-emitting right-hand side on 2026-12-11.
- **`learn.css` in the Lichess corpus.** An extender that reaches a placeholder
  through two chains is listed twice by dart (`.w, .w`), and which duplicate
  survives depends on `ExtensionStore` bookkeeping order. We emit it once.
- **`[a="b\\c"]`** — an attribute value holding a literal backslash. dart writes
  `[a=b\\c]`, which is not stable under its own compiler: feeding that output
  back through dart-sass 1.104.1 gives `[a=b\\c ]`, a different string again. We
  write `[a="b\\c"]`, which is valid and round-trips. Every other
  attribute-value shape matches (#61).
- **`color.alpha(red, 1)`** reports `Only 1 argument allowed, but 1 were
  passed.` in dart — two arguments reported as one, with the verb disagreeing
  with the count. It is an artifact of dart's overloaded declaration of
  `alpha()`. We report the real count. (The *wording* of that message is
  matched: `alpha()` does not say "positional" where other members do.)
- **Runaway recursion** (#308, measured 2026-11-24). dart-sass catches its
  stack overflow as a compile error only inside an `@import` chain
  (`Error: Stack Overflow` with the import's span, exit 65). For a recursive
  `@function` or `@mixin`, or for deeply nested source, it prints
  `Unexpected exception: Stack Overflow` with a Dart stack trace and exits
  255. We report `Error: Stack Overflow` as a compile error in every case,
  pointing at the call that recursed, exit 65. How deep each compiler gets
  before that differs too: dart about 530 `@function` levels, sasso's CLI
  about 9500 (see `Options::with_stack_limit`).

  For a value nested at run time (#312, measured 2026-11-26 against dart
  1.104.1), both compilers build it and fail on the first walk that goes
  past their stack: dart's stack is deeper, so a value dart can still
  serialize may already be `Stack Overflow` here. A few walks dart makes
  and sasso does not go the other way: a 200,000-deep map key or `$l / 2`
  overflows in dart and compiles here. A deep calculation compared with
  itself (`$c == $c`) is `true` in dart and `Stack Overflow` here: dart
  compares calculations structurally too, but its stack reaches further.

## Version skew worth knowing

Lichess's own build bundles **dart-sass 1.100.0**, not 1.104.1, and those two
darts already disagree with each other on that corpus — measured 2026-09-17,
one dart against the other, no sasso involved:

| | files differing, dart 1.100.0 vs 1.104.1 |
|---|---|
| `--style=expanded` | 8 / 148 |
| `--style=compressed` | **100 / 148** |

So a comparison against a different dart than the one above is measuring mostly
that difference. Every number in this file is against 1.104.1; any comparison
should say which dart it used.
