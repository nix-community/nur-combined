{ vscode-oss }:

# From-source VS Code (Code - OSS) plus the TypeScript patches that the
# vscodium_patched variant applies:
#   - ask to trust the authors when a project is first opened, instead of
#     silently staying in restricted mode (workspace trust prompts are off by
#     default since vscode 1.143: security.workspace.trust.startupPrompt);
#   - "Add to .gitignore" escapes leading `#` / `!` (e.g. Emacs autosaves like
#     `#stlc.v#` → `\#stlc.v#`).
# The patch files are shared with vscodium_patched.
vscode-oss.override {
  pname = "vscode-oss_patched";
  extraPatches = [
    ../vscodium_patched/patches/gitignore-hash-escape.patch
    ../vscodium_patched/patches/workspace-trust-prompt.patch
  ];
  description = "Open source VS Code build from microsoft/vscode source (Code - OSS; prompt for workspace trust on first open; escape leading #/! in .gitignore)";
}
