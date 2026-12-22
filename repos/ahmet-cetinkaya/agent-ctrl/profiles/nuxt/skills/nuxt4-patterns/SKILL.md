---
name: nuxt4-patterns
description: Nuxt 4 app patterns for hydration safety, performance, route rules, lazy loading, and SSR-safe data fetching with useFetch and useAsyncData. Use when fixing hydration mismatches, choosing a rendering mode per route, or fetching data in a Nuxt 4 app.
---

# Nuxt 4 Patterns

## Hydration

- Keep `Date.now()`, `Math.random()`, storage reads, and browser APIs out of the first render. Move them to `onMounted()`, `ClientOnly`, or a `.client.vue` component.
- Use Nuxt's `useRoute()`, not the one from `vue-router`. Do not render from `route.fullPath`: the server never sees the URL fragment.
- `ssr: false` is for areas that only work in the browser, not a fix for a mismatch.

## Data fetching

- Page data comes from `useFetch`, or from `useAsyncData` for a custom key or several sources. A top-level `$fetch` runs twice: on the server and again on hydration.
- The key must contain every parameter that changes the result, or users share one entry:

```ts
const { data: article, status } = await useAsyncData(
  () => `article:${route.params.slug}`,
  () => $fetch(`/api/articles/${route.params.slug}`),
)
```

- `useAsyncData` handlers have no side effects. Use `$fetch` for writes in event handlers.
- Load non-critical data with `lazy: true` and render its `status`. Use `server: false` only when neither SEO nor the first paint needs the data.
- Trim the payload with `pick` or `transform`.

## Route rules

Choose per route group: `prerender` for static pages, `swr` or `isr` for catalogs, `ssr: false` for a private dashboard.

Put `cache` or `swr` on an API route only when its response is the same for every user. A cached personal response reaches other users.

## Performance

- Prefix a non-critical component with `Lazy` and add `v-if`, so that its chunk loads only when it is needed.
- Use `hydrate-on-visible` or `hydrate-on-idle` below the fold. A changed prop hydrates the component at once.
- Use `NuxtLink` for internal links; it prefetches the chunk and the payload.
