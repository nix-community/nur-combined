# skill-creator

## Source

- Upstream: https://github.com/anthropics/skills/tree/main/skills/skill-creator (retrieved 2026-11-12, main branch).
- Copied verbatim: `SKILL.md`, `agents/` (analyzer, comparator, grader), `references/schemas.md`, `scripts/` (eval loop, benchmark aggregation, description optimizer, validator, packager), `eval-viewer/` (report generator and viewer), `assets/`, `LICENSE.txt`.
- No local modifications at import time. Upstream license file kept inside the skill directory.

## Why vendored whole

Unlike the other nine composed skills, this one is a tool suite: `SKILL.md` orchestrates the bundled Python scripts and subagents by relative path, so trimming files would break the loop (`run_loop.py`, `aggregate_benchmark.py`, `improve_description.py` reference each other and `eval-viewer/`). The eleventh skill, `agent-browser`, already ships as an uncomposed wrapper; this one ships as an uncomposed upstream copy for the same reason.

## Notes

- Scripts run under the caller's Python; they invoke `claude` for eval runs. Nothing here is applied automatically — the skill acts only when explicitly invoked for creating or improving skills.
- Pinning to a release is not possible yet (no version tags upstream); the retrieval date above is the pin. Re-vendor by re-downloading the subdirectory and diffing.
- Local modifications to `SKILL.md`, to repeat after a re-vendor: removed the effort booster after "How to think about improvements", and rewrote the all-caps eval-viewer reminder in the Cowork section as one plain instruction.
