---
name: react-performance
description: React and Next.js performance rules adapted from Vercel Engineering's React Best Practices, covering waterfalls, bundle size, server work, client data, re-renders, and rendering. Use when writing, reviewing, or refactoring React/Next.js code for performance.
---

# React Performance

Measure before you change anything: name the metric (LCP, INP, CLS, or bundle size), its value now, and its value after. Work in the order below, because an extra request or a large bundle costs more than any re-render. Adapted from Vercel Labs [`react-best-practices`](https://github.com/vercel-labs/agent-skills/tree/main/skills/react-best-practices) (MIT, v1.0.0).

## 1. Waterfalls (LCP)

- Start independent requests together with `Promise.all`. With a partial dependency, start all of them early and await each one late.
- Check synchronous conditions before an `await`, and move an `await` into the branch that uses it.
- Sibling Server Components fetch in parallel; two awaits inside one component do not. Split the component.
- Put `<Suspense>` close to the slow data and reserve its space, or the late content shifts the layout (CLS).

## 2. Bundle size (LCP, TBT)

- Import from the module, not from a barrel file. In Next.js, list a library in `optimizePackageImports` instead of rewriting each import.
- Load a heavy or conditional component with `next/dynamic` or `import()`, from an explicit path. A template string in `import()` bundles every file that can match.
- Load analytics and support widgets after hydration (`next/script`, `lazyOnload`).

## 3. Server

- Every server action is a public endpoint. Authenticate and authorize inside it.
- Module-level mutable state is shared between users. Keep request data in request scope.
- `React.cache()` removes duplicate reads within one request. Across requests use `'use cache'` when Cache Components is on, `unstable_cache` when it is not, or an LRU cache.
- Pass a Client Component only the fields that it renders; props are serialized into the HTML.
- Run logging and analytics in `after()`.

## 4. Client data

Use the project's query library for shared data, not `useEffect` with `fetch`. It removes duplicate requests and handles races.

## 5. Re-renders (INP)

If the React Compiler is on, do not add or ask for `memo`, `useMemo`, or `useCallback`; it does that. The rest still applies:

- Derive values during render, not in an effect.
- Subscribe to the smallest derived value (`s.cart.length > 0`, not `s.cart`). Read state that only a callback needs inside the callback.
- Do not define a component inside a component: it remounts on every render.
- `items ?? []` creates a new array each time. Move the empty default to a module constant.
- Mark an expensive, non-urgent update with `startTransition` or `useDeferredValue`.
- Write a ref in an effect or handler, never during render.

## 6. Rendering

- Long list: virtualize it, or use `content-visibility: auto` with `contain-intrinsic-size`.
- `<Activity mode="hidden">` keeps state and DOM but unmounts Effects. Stop media and subscriptions in the Effect cleanup.
- `{count && <Badge />}` renders `0`. Compare explicitly.
- Set the theme before hydration with an inline script. Use `suppressHydrationWarning` only on a leaf whose value is known to differ.

## Related

Agents: `react-reviewer`, `react-build-resolver`. Commands: `/react-review`, `/react-build`, `/react-test`.
