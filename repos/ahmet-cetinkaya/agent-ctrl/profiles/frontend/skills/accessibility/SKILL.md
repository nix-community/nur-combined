---
name: accessibility
description: Design, implement, and audit inclusive digital products using WCAG 2.2 Level AA. Use when building or reviewing components, forms, or dialogs on web, iOS, or Android, or auditing a page for accessibility.
---

# Accessibility (WCAG 2.2 AA)

Build with native elements first; add ARIA only where no native element fits. Report each finding with its success criterion, the user it blocks, and the fix.

## Checklist

**Perceivable**
- Text contrast is at least 4.5:1, or 3:1 for large text, icons, and control borders (1.4.3, 1.4.11).
- Informative images have a text alternative; decorative ones have `alt=""`. Color is never the only signal (1.1.1, 1.4.1).
- The page reflows at 400% zoom without two-way scrolling (1.4.10).

**Operable**
- Everything works with the keyboard, in a logical order, with a visible focus indicator (2.1.1, 2.4.7). No positive `tabindex`; no `aria-hidden` on a focusable element.
- A focused element is not hidden behind a sticky header or overlay (2.4.11).
- Targets are at least 24x24 CSS px on the web (2.5.8), 44x44 pt on iOS, and 48x48 dp on Android.
- Every drag has a single-pointer alternative (2.5.7).
- `prefers-reduced-motion` removes movement, not only its duration.

**Understandable**
- Each field has a real label; a placeholder is not a label. An error is text, linked with `aria-describedby`, and says how to fix the problem (3.3.1, 3.3.3).
- Do not ask for the same data twice in one flow (3.3.7).

**Robust**
- Custom controls expose name, role, value, and state (4.1.2).
- Status changes are announced without moving focus (4.1.3): `role="status"` for progress, `role="alert"` for errors only.

## Dialogs and menus

Use the native `<dialog>` with `showModal()` or the project's dialog primitive. Focus moves in, stays in, leaves with Escape, and returns to the opener. A menu returns focus to its trigger.

## Native mapping

| Need | Web | SwiftUI | Compose |
| --- | --- | --- | --- |
| Name | `<label>`, visible text, `aria-label` for icon-only | `.accessibilityLabel()` | `contentDescription` |
| Hint | `aria-describedby` | `.accessibilityHint()` | `onClickLabel` |
| State | `aria-expanded`, `aria-checked` | `.accessibilityValue()` | `stateDescription` |
| Announcement | live region | `AccessibilityNotification.Announcement(...).post()` | `liveRegion` |

## Verify

Run axe on the rendered page, then do what it cannot: complete the flow with the keyboard only, zoom to 400%, and listen to it once with a screen reader. Say which of these you did not do.
