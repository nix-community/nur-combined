---
name: motion-foundations
description: Motion tokens, spring presets, performance rules, reduced motion, and SSR safety for React / Next.js using motion/react. The other motion skills build on it. Use when starting any animated component, setting up motion tokens or reduced-motion support, or deciding whether to animate at all.
version: 1.0
tags: [motion, animation, performance, accessibility]
category: frontend
author: jeff
---

# Motion Foundations

The tokens and rules that `motion-patterns` and `motion-advanced` build on. If the project already has motion tokens, use those and skip the ones below.

An animation must guide attention, communicate state, or keep spatial continuity. Otherwise leave it out. It must never delay input.

## Rules

1. Import from `motion/react`, never from `framer-motion`, in a file marked `"use client"`.
2. Wrap the app in `<MotionConfig reducedMotion="user">`. It turns off transform and layout animation for users who ask for reduced motion and keeps opacity. Handle `useScroll` effects and autoplay yourself with `useReducedMotion()`.
3. `initial` is written into the server HTML. Content with `opacity: 0` stays invisible until the script runs, so use `initial={false}` for anything that must be readable on first paint.
4. Read `window`, `navigator`, and random values after mount. They, not `initial`, cause hydration mismatches.
5. Animate `transform` and `opacity`. `width`, `height`, `top`, and `margin` trigger layout on every frame.
6. Durations, easings, and springs come from the token file, so timing stays consistent and changes in one place.

## Tokens

```ts
// lib/motion-tokens.ts
export const motionTokens = {
  duration: { instant: 0.08, fast: 0.18, normal: 0.35, slow: 0.6, crawl: 1.0 },
  easing: { smooth: [0.22, 1, 0.36, 1], sharp: [0.4, 0, 0.2, 1], linear: [0, 0, 1, 1] },
  distance: { xs: 4, sm: 8, md: 16, lg: 24, xl: 48 },
  scale: { subtle: 0.98, press: 0.95, pop: 1.04 },
} as const

export const springs = {
  snappy: { type: "spring", stiffness: 300, damping: 30 },
  gentle: { type: "spring", stiffness: 120, damping: 14 },
  bouncy: { type: "spring", stiffness: 400, damping: 10 },
  instant: { type: "spring", stiffness: 600, damping: 35 },
  release: { type: "spring", stiffness: 200, damping: 20, restDelta: 0.001 },
} as const
```

| Duration | Use | Spring | Use |
| --- | --- | --- | --- |
| `instant` | tooltip, focus ring, badge | `instant` | tooltip, popover, dropdown |
| `fast` | button feedback, icon swap | `snappy` | buttons, chips, navigation |
| `normal` | modal, card expand | `gentle` | cards, modals, panels |
| `slow` | hero, full-page transition | `bouncy` | empty states, onboarding |
| `crawl` | rare storytelling | `release` | after a drag |
