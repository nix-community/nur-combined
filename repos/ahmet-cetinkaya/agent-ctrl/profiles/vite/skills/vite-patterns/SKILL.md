---
name: vite-patterns
description: Vite 8 option names, common traps with env variables, source maps, library mode, SSR, containers, and monorepos, and slow dev server diagnosis. Use when working with vite.config.ts, Vite plugins, or Vite-based projects.
---

# Vite Patterns

Written for Vite 8 (Rolldown and Oxc). Check the installed major version first; option names differ before it.

## Vite 8 names

| Need | Vite 8 | Vite 7 and older |
| --- | --- | --- |
| Bundler options | `build.rolldownOptions` | `build.rollupOptions` |
| Vendor chunks | `output.codeSplitting.groups: [{ name, test }]` | `output.manualChunks` (the object form was removed in 8) |
| React plugin | `@vitejs/plugin-react` v6, no Babel; add `@rolldown/plugin-babel` if you need a Babel plugin | `plugin-react`, or `plugin-react-swc` |
| `tsconfig` paths | `resolve.tsconfigPaths: true` | `vite-tsconfig-paths` |
| Minifier | `oxc` (default) or `terser` | `esbuild` |
| Custom HMR hook | `hotUpdate` | `handleHotUpdate` |

## Traps

- **`vite build` does not type-check.** Run `tsc --noEmit` in CI or add `vite-plugin-checker`.
- **`VITE_` variables are public.** They are inlined into the bundle. Secrets stay on a server. Never set `envPrefix: ''`, and do not pass `loadEnv(mode, root, '')` values into `define`.
- **Production source maps expose the source.** Use `'hidden'`, upload them to the error tracker, and do not deploy them.
- **`vite preview` is a smoke test**, not a production server. Run it before a release, because CJS dependencies can behave differently in dev and in the build.
- **Old tabs request deleted chunks after a deploy.** Keep the previous `assets/` for a while, and reload on the `vite:preloadError` event.
- **A library bundles its peers** unless `external` lists every peer dependency, including `react/jsx-runtime`. Types need `vite-plugin-dts` or `tsc --emitDeclarationOnly`.
- **SSR fails on an ESM-only or untranspiled package:** add it to `ssr.noExternal`. Add a native package to `ssr.external`.
- **In a container** set `server.host: true`; behind a proxy also set `server.hmr.clientPort`.
- **In a monorepo** a file outside the root is blocked until `server.fs.allow` lists the workspace root.
- **Phantom errors after a dependency change** come from `node_modules/.vite`. Run once with `--force`.
- **One chunk per package** creates hundreds of requests. Group by how often the code changes.
- Mutate `import.meta.hot.data`; do not reassign it.

## Slow dev server

1. Import from the module, not from a barrel file: one symbol from a barrel loads every file behind it.
2. Run `vite --profile`, use the app, press `p` and Enter, and open the `.cpuprofile` in Speedscope. The usual cause is a plugin hook.
3. Pre-transform known entries with `server.warmup.clientFiles`.
4. Add a CJS dependency that triggers a late re-optimization to `optimizeDeps.include`.
