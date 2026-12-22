---
name: motion-patterns
description: Which Motion API to use for common React / Next.js UI animation, and where each one goes wrong. Built on motion-foundations tokens. Use when animating a modal, toast, list, accordion, page transition, or scroll section.
version: 1.0
tags: [motion, animation, ui-patterns]
category: frontend
author: jeff
---

# Motion Patterns

Which API to use for common UI animation, and where each one goes wrong. Take durations and springs from `motion-foundations`.

| Situation | Use | Watch for |
| --- | --- | --- |
| An element appears or disappears | `AnimatePresence` around the condition | The direct child needs a stable `key` and an `exit`, or it vanishes at once. |
| Content swap | `mode="wait"` | Enter starts after exit ends, so keep both short. |
| Items leave a list | `mode="popLayout"` with `layout` on the items | The child component must forward its `ref`. |
| List entrance | `staggerChildren` on the parent variants | 0.05-0.10 s per item. Cap the total, or a long list makes the user wait. |
| Size change in place | `layout` | Only on small subtrees. Add `layout="position"` to text, or it stretches. |
| The same element in two places | `layoutId` | One mounted element per id at a time. |
| Reveal on scroll | `whileInView` with `viewport={{ once: true }}` | Repeating it on every scroll distracts. |
| Value tied to scroll | `useScroll` with `useTransform` | It ignores `MotionConfig`; turn it off for reduced motion yourself. |
| Accordion | `height: "auto"` on one small panel, or CSS `grid-template-rows` | `scaleY` squashes the text. |

## Dialogs

Animation does not make a dialog. Animate the project's dialog primitive, which already handles the focus trap, Escape, scroll lock, and focus return. Keep it mounted until the exit animation ends (`forceMount` in Radix, inside `AnimatePresence`).

## Page transitions in the Next.js App Router

Animating `children` in a layout shows the new page's content inside the old page's exit, because the router swaps it before the exit ends. Use an enter-only animation in `template.tsx`, or React's `<ViewTransition>`. Next.js 16.3 and later need no configuration for it; older versions need `experimental.viewTransition`.
