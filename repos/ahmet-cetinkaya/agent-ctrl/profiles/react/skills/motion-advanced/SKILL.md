---
name: motion-advanced
description: Motion for React beyond ordinary UI, covering drag and swipe gestures, reordering, text and number animation, SVG path drawing, and imperative sequences with useAnimate. Requires motion-foundations. Use when building drag, swipe, reorder, text, or SVG animations, or a multi-step sequence.
version: 1.0
tags: [motion, animation, advanced, gestures, svg]
category: frontend
author: jeff
---

# Advanced Motion

Drag, gestures, SVG, text, and imperative sequences. Take durations and springs from `motion-foundations`; use `motion-patterns` for ordinary UI.

| Situation | Use |
| --- | --- |
| Drag that settles naturally | `drag` with `dragConstraints` and `dragTransition` |
| Reorder a list | `Reorder.Group` and `Reorder.Item`; for several lists or keyboard sorting use a drag-and-drop library |
| Pointer-following value | `useMotionValue` with `useSpring` |
| Value derived from another | `useTransform`; it updates without a re-render |
| Several steps in order | `useAnimate` with `await` |
| Number counter | `animate(from, to, { onUpdate })` that writes to a ref |
| Draw an SVG line or ring | `pathLength` from 0 to 1 |

## Rules

1. **Combine distance and velocity.** A flick counts only after the element has moved, and in the direction of the drag:

```tsx
onDragEnd={(_, { offset, velocity }) => {
  if (offset.y > 120 || (offset.y > 20 && velocity.y > 500)) onClose()
}}
```

2. **Give every drag another way.** A sheet also closes with a button and Escape; a reorderable list also has move buttons (WCAG 2.5.7).
3. **Set `touch-action`** on an element that drags on one axis (`pan-y` for a horizontal swipe), and test on a touch device.
4. **Pause infinite animation** when the page is hidden, and do not start it for users who prefer reduced motion.
5. **Clean up.** Return `controls.stop` or remove the listener in the effect that started it. `useAnimate` stops its own animations on unmount.
6. **Keep split text readable.** Put the full text in `aria-label` on the parent and hide the animated pieces from screen readers.
7. **Morph SVG paths only between paths with the same commands.** Others snap instead of interpolating.
