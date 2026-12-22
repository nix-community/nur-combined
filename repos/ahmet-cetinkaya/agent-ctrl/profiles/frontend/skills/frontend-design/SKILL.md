---
name: frontend-design
description: Create distinctive, production-grade frontend interfaces with high design quality. Use this skill when the user asks to build web components, pages, artifacts, posters, or applications (examples include websites, landing pages, dashboards, React components, HTML/CSS layouts, or when styling/beautifying any web UI). Generates creative, polished code and UI design that avoids generic AI aesthetics.
license: Complete terms in LICENSE.txt
---

This skill guides creation of distinctive, production-grade frontend interfaces that avoid generic "AI slop" aesthetics. Implement real working code with exceptional attention to aesthetic details and creative choices.

The user provides frontend requirements: a component, page, application, or interface to build. They may include context about the purpose, audience, or technical constraints.

## Design Thinking

Before coding, understand the context and commit to one clear aesthetic direction:
- **Purpose**: What problem does this interface solve? Who uses it?
- **Tone**: Choose a tone that fits the audience and purpose, for example brutally minimal, maximalist, retro-futuristic, organic/natural, luxury/refined, playful/toy-like, editorial/magazine, brutalist/raw, art deco/geometric, soft/pastel, or industrial/utilitarian. An internal tool or a form usually wants a quiet one.
- **Constraints**: Technical requirements (framework, performance, accessibility).
- **Differentiation**: What is the one thing someone will remember?

Bold maximalism and refined minimalism both work: what matters is that every choice follows from the direction, not how intense it is.

Then implement working code (HTML/CSS/JS, React, Vue, etc.) that is:
- Production-grade and functional
- Visually striking and memorable
- Cohesive with a clear aesthetic point-of-view
- Meticulously refined in every detail

## Frontend Aesthetics Guidelines

Focus on:
- **Typography**: Choose fonts that are beautiful, unique, and interesting. Avoid generic fonts like Arial and Inter; opt instead for distinctive choices that elevate the frontend's aesthetics; unexpected, characterful font choices. Pair a distinctive display font with a refined body font.
- **Color & Theme**: Commit to a cohesive aesthetic. Use CSS variables for consistency. Dominant colors with sharp accents outperform timid, evenly-distributed palettes.
- **Motion**: Use animations for effects and micro-interactions. Prioritize CSS-only solutions for HTML. Use Motion library for React when available. Focus on high-impact moments: one well-orchestrated page load with staggered reveals (animation-delay) creates more delight than scattered micro-interactions. Use scroll-triggering and hover states that surprise.
- **Spatial Composition**: Unexpected layouts. Asymmetry. Overlap. Diagonal flow. Grid-breaking elements. Generous negative space OR controlled density.
- **Backgrounds & Visual Details**: Create atmosphere and depth rather than defaulting to solid colors. Add contextual effects and textures that match the overall aesthetic. Apply creative forms like gradient meshes, noise textures, geometric patterns, layered transparencies, dramatic shadows, decorative borders, custom cursors, and grain overlays.

Unless the user or the existing design system asks for them, avoid the defaults that make a page look generated:
- Inter, Roboto, Arial, Space Grotesk, or the system font stack as the display face
- purple gradients on white, or a cream background with a single terracotta or amber accent
- an italic accent word in the headline
- numbered "01 / 02 / 03" section labels and small monospace labels above headings
- pill-shaped buttons and badges everywhere, and a hero followed by three equal cards

Choose the theme, fonts, and layout from this project's context rather than from the last design you made.

Match implementation complexity to the direction. A maximalist design needs elaborate code with animation and effects; a minimal one needs restraint and careful spacing, typography, and detail.
