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

A Prepack (`prepack-revived`) pass was tried instead of Prettier, but Prepack
cannot process this bundle. Prepack parses input as a browser script, so it
rejects the ESM `import` syntax. It has no model for Node globals such as
`process` and `require`. It also executes top-level code, while `cli.js`
starts its async CLI entry point there.
