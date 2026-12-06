# Unigram desktop 13.3.1 rebase progress

Status as of 2026-12-06. The port has been rebased far enough to compile
through the source tree, but the Linux project does not build yet. Do not
commit or push the package changes until `nix build .#unigram-desktop` passes.

## Goal

Rebase the Uno Platform/Skia desktop port from upstream Unigram 12.10.2 to
13.3.1 while keeping the port complete and reducing the local patch footprint.
The upstream port originally came from Lunigram and is maintained here as
`port/Telegram.Linux`.

## Working tree state

The following package files are committed as a WIP change on this branch, but
the package does not build yet and must not be pushed until it does:

- `by-name/un/unigram-desktop/package.nix` - bumps upstream to 13.3.1 and
  refreshes the TDLib schema and libprisma grammar pins.
- `by-name/un/unigram-desktop/port/Telegram.Linux/Telegram.Linux.csproj` -
  adjusted for files removed or added by the 13.3.1 rebase.
- `by-name/un/unigram-desktop/port/shared.patch` - regenerated full source
  patch, 645 changed files, 67,679 lines, SHA-256
  `6c5057b6f1d28262564a114c5fc525bf13dec642d62dce07392151b55139a7c5`.

The repaired patch was verified against the pinned 13.3.1 source with:

```sh
patch -p1 --forward --fuzz=0 < by-name/un/unigram-desktop/port/shared.patch
diff -qr --exclude=.git /tmp/unigram-rebase/current.sUjQ9a <patched-source>
```

It applies cleanly and reproduces the scratch tree exactly. It contains no
binary hunks.

## Repairs already made

The scratch tree is `/tmp/unigram-rebase/current.sUjQ9a` (upstream tag
`423bcc8`, port commit `d5db82a`, followed by uncommitted repairs). Nineteen
source files are repaired there, most importantly:

- Replaced stale 12.10.2 merge blocks with 13.3.1 implementations in
  `FormattedTextBlock.Selectable.cs`, `MessageBubblePanel.cs`,
  `ProgressBarRing.cs`, `StickerDrawerViewModel.cs`, `MainPage.xaml.cs`,
  `ProfilePage.xaml.cs`, `DialogViewModel.cs`, and
  `SettingsStorageOptimizationPage.xaml.cs`.
- Repaired preprocessor and region balance in the chat cells, history arrows,
  `CorePage`, `PhoneTextBox`, `SettingsExpander`, `Logger`, and
  `NavigationService`.
- Changed the literal NUL byte in `Telegram/Common/Locale.cs` to the valid
  C# escape `'\0'`; this removes the accidental binary diff and keeps the
  Linux locale branch in the patch.
- Restored the missing `lock (_lock)` closing brace in `Telegram/Logger.cs`.

To regenerate the patch from the scratch tree:

```sh
git -C /tmp/unigram-rebase/current.sUjQ9a diff --no-ext-diff upstream -- Telegram \
  > by-name/un/unigram-desktop/port/shared.patch
```

## Current build failure

`nix build .#unigram-desktop --no-link` now reaches compilation and fails with
584 compiler errors. The build log used for the handoff is:

```text
/nix/store/d7i1714v62k3h8z08i1qxqq7v2n3jmc5-unigram-desktop-13.3.1.drv
```

The dominant failure is missing 13.3.1 types whose source files are not in the
explicit `Telegram.Linux.csproj` source list, for example:

- `GroupedItemsView`, `StickerListGroup`, `StickerSetGroup`, and
  `StickerResultsGroup` in the sticker drawer types.
- `ScrollViewerIncrementalLoader`, `ThemeShadowEx`, `VideoPreloader`,
  `GlyphShadow`, `SelectableFileButton`, `AutomaticDragHelper`, and
  `CellSelection` used by cells and pages.
- `Grams`, `Business`, `RichEditor`, `Stars`, `SettingsSuggestion`,
  `ISavedMessagesTopicDelegate`, and related view model and delegate types.

## Next steps

1. Reconcile `port/Telegram.Linux/Telegram.Linux.csproj` with the complete
   13.3.1 source tree. Add missing `Compile`, `Page`, and `AdditionalFiles`
   entries rather than deleting usage from ported pages.
2. Rebuild and continue fixing real compatibility errors; then update the
   stale README text that still says the package is based on 12.10.2.
3. Make the update script regenerate the patch together with the source pin,
   rather than leaving `shared.patch` as a hand-maintained companion.
4. Verify with `nix build .#unigram-desktop --no-link`, run the app as far as
   this host allows, then `nixfmt` the changed Nix files and commit.

The failing package work is kept in the local WIP commit for the next session.
