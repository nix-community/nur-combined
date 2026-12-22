---
name: flutter-dart-code-review
description: Flutter/Dart code review checklist for any state management library, covering crashes and leaks, state, rebuilds, security, localization, accessibility, and tests. Use when reviewing Flutter or Dart changes.
---

# Flutter and Dart Code Review

Review against the project's own state management, routing, and DI conventions; do not propose another library. Report only what the changed code does wrong, with file and line, the failure a user would see, and the fix. Skip what `flutter analyze` already reports.

## Crashes and leaks (check first)

- `BuildContext` used after an `await` without `if (!context.mounted) return;`, or stored in a field, singleton, or state manager.
- `setState` in an async callback without a `mounted` check.
- A subscription, `StreamController`, `Timer`, `AnimationController`, `TextEditingController`, or `FocusNode` that is not disposed.
- `!` or `late` on a value that can be missing at runtime; an unchecked cast on JSON or route arguments.
- A `Future` that is neither awaited nor passed to `unawaited()`: its error is lost.
- `catch (e)` that swallows an error, or that catches `Error` subtypes, which are bugs.

## State

- Loading, error, and data are one sealed or async type, not separate booleans that can contradict each other. The UI handles every variant.
- State is replaced, not mutated in place. Every field takes part in `==`, and collections are not exposed as mutable.
- Per solution: BLoC, no bloc depends on another bloc; Riverpod, `watch` in `build` and `read` in callbacks; MobX, GetX, and Signals, state changes only through the reactive API.

## Rebuilds and rendering

- No network call, subscription, sorting, or parsing in `build()`.
- The consumer sits as low as possible and selects only the field it needs.
- Reusable UI is a widget class, not a `_buildX()` method, so that `const` and element reuse work.
- `ListView.builder` for a long list, a `ValueKey` when items reorder, no `UniqueKey` in `build()`.
- Images decode at display size (`cacheWidth`). `MediaQuery.sizeOf(context)` instead of `MediaQuery.of(context).size`.

## Security

- Tokens are in platform secure storage, not in `SharedPreferences`, logs, or error reports.
- No server secret in the app. A value passed with `--dart-define` can be extracted from the binary.
- Deep link parameters are validated before navigation or an API call.

## User-facing

- Text comes from the localization files, with plurals and placeholders in ICU syntax, not concatenation. Dates and numbers follow the locale.
- Colors and text styles come from the theme, and the screen works in dark mode and with large text.
- Tap targets are at least 48x48 dp, and icon-only buttons have a semantic label.
- Raw exception text never reaches the user.

## Tests

New state transitions have a test, including the error path. Prefer `pump(duration)` when an animation repeats: `pumpAndSettle` never finishes there.
