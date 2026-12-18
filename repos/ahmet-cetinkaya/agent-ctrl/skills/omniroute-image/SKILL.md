---
name: omniroute-image
description: Generate an image through the OmniRoute gateway's OpenAI-compatible images endpoint and save it as an image file. Use whenever the user asks to create, draw, or illustrate an image and no built-in image tool is available, for example in Codex or Antigravity through the gateway. Not for editing existing images and not for charts or diagrams that code can render.
---

# omniroute-image

Calls `POST <gateway>/images/generations` through `scripts/generate.sh`. The script tries a model chain in order and stops at the first image.

## Trigger

The user asks for a new picture, illustration, logo draft, or visual, and the session has no working image tool of its own.

## Non-trigger

- Editing or extending an existing image: the working model, Antigravity, rejects edits.
- Charts, diagrams, and UI mockups that code can render exactly.

## Run

```bash
bash <skill-directory>/scripts/generate.sh "<prompt>" <output-file>
```

`<skill-directory>` is the folder that holds this `SKILL.md`, for example `~/.claude/skills/omniroute-image`. The script prints `ok: <model> -> <file>` on success, one `skip:` line per model that failed, and exits 1 when all fail.

Open the saved file and look at it before reporting. Describe the prompt in English for the best result, and keep text inside the image short, because rendered text is often misspelled.

## Configuration

| Variable | Effect |
| --- | --- |
| `OMNIROUTE_BASE_URL` | Gateway address. It already ends in `/v1`. Falls back to `ANTHROPIC_BASE_URL`, which Claude Code sets. |
| `OMNIROUTE_AUTH_TOKEN` | Gateway token. Falls back to `ANTHROPIC_AUTH_TOKEN`. Never print it. |
| `OMNIROUTE_IMAGE_MODELS` | Comma-separated chain, best first. Default: `codex/gpt-image-2.5-flare,antigravity/gemini-3.1-flash-image`. |

`zsh/common.zshrc` exports both from the catalog `.env` in every new shell, so Codex and `agy` sessions find them. Claude Code needs no export.

## Model notes

Verified against the gateway on 2026-12-16:

- `antigravity/gemini-3.1-flash-image` works and returns a 1024×1024 image as `b64_json`, in JPEG format. The file keeps the returned format whatever its extension says, so name it `.jpg`.
- `codex/*` image models return 400 `No credentials for image provider: codex` until the gateway's Codex connection has image access. The script skips them and moves on.
- `openrouter/*` returns 402 (no credits), and `nvidia/*` and `huggingface/*` FLUX and SDXL return 410 (retired).

Model IDs must read `provider/model`. The `agy/`, `cx/`, and `kc/` aliases are rejected here. Re-check the chain with `curl -s "$OMNIROUTE_BASE_URL/images/generations" -H "Authorization: Bearer $OMNIROUTE_AUTH_TOKEN"`, which lists the registered image models. Antigravity works although that list omits it.
