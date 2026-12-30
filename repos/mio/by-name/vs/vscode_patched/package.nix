{ vscode }:

# From-source Visual Studio Code with our changes.  The base vscode package
# matches the official Microsoft product configuration; this variant disables
# Microsoft telemetry, experiments, crash reporting and self-updates, and adds
# these TypeScript patches:
#   - telemetry and online-service setting defaults are off;
#   - ask to trust the authors when a project is first opened, instead of
#     silently staying in restricted mode (workspace trust prompts are off by
#     default since vscode 1.143: security.workspace.trust.startupPrompt);
#   - "Add to .gitignore" escapes leading `#` / `!` (e.g. Emacs autosaves like
#     `#stlc.v#` → `\#stlc.v#`).
# The workspace-trust and gitignore patch files are shared with vscodium_patched.
vscode.override {
  pname = "vscode_patched";
  disableTelemetry = true;
  extraPatches = [
    ./patches/disable-telemetry.patch
    ../vscodium_patched/patches/gitignore-hash-escape.patch
    ../vscodium_patched/patches/workspace-trust-prompt.patch
  ];
  description = "Open source Visual Studio Code build from microsoft/vscode source (telemetry disabled; prompt for workspace trust on first open; escape leading #/! in .gitignore)";
}
