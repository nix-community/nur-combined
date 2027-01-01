# claude-code

Claude Code CLI, rebuilt from the JavaScript bundle in the npm package.

Anthropic does not publish the CLI source. Releases up to `2.1.112` ship the
built JavaScript (`cli.js`) in the npm tarball. The build unminifies that
bundle with Prettier, then `bun build --compile` turns it into a native
executable. Release `2.1.113` and later contain only a precompiled Bun AOT
binary (machine code, no JavaScript), so they cannot be compiled from source.
The update script picks the newest npm release that still ships `cli.js`.

The readable JavaScript is available as `passthru.deobfuscated`:

```sh
nix build .#claude-code.deobfuscated --no-link --print-out-paths
```

A Prepack (`prepack-revived`) pass is also available:

```sh
nix build .#claude-code.prepacked --no-link --print-out-paths
```

The `prepack-revived` package carries local patches that let Prepack:
- parse modern syntax and ESM modules, lowering `import` bindings to
  `require()` calls;
- keep calls to async functions residual, so the top-level CLI entry point
  is not run while evaluating the bundle;
- raise Node's stack limit for the large bundle.

Prepack leaves placeholder calls for `import.meta`, dynamic `import()`, and
private-in brand checks (`__prepack_import_meta`, `__prepack_dynamic_import`,
`__prepack_private_in`). These are for reading the deobfuscated output, not
for running it as-is. Mangled names remain in both the Prettier and Prepack
outputs.
