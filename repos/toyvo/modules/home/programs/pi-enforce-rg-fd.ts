/**
 * Enforce `rg` over `grep` and `fd` over `find`.
 *
 * Models ignore the soft AGENTS.md instruction, so this blocks model `bash`
 * tool calls that invoke GNU `grep`/`egrep`/`fgrep` or `find` and tells the
 * model to retry with `rg`/`fd` (both are on pi's PATH via extraPackages).
 * `git grep` is exempt — it is a git builtin, not GNU grep.
 *
 * Detection is per shell segment (split on `| & ;` newlines and command
 * substitution chars): only a segment whose command word itself is
 * grep/egrep/fgrep/find triggers. That catches pipes and chains
 * (`ps aux | grep foo`, `find . && echo done`) while ignoring mentions in
 * arguments, strings, or comments (`echo grep`, `# grep this`).
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const BLOCKED_COMMANDS = new Set(["grep", "egrep", "fgrep", "find"]);

/** Split a shell command line into segments, one per piped/chained command. */
function segmentsOf(command: string): string[] {
  return command.split(/[|&;\n`$()]+/);
}

/** Command word of a segment, minus wrapper prefixes, `VAR=x` env, and any path. */
function commandWord(segment: string): string {
  let rest = segment.trim();
  let prev = "";
  while (prev !== rest) {
    prev = rest;
    rest = rest.replace(
      /^(?:sudo|time|command|builtin|exec|nohup|env)(\s+|$)/,
      "",
    );
    const m = rest.match(/^([A-Za-z_][A-Za-z0-9_]*=\S+\s+)+(.*)$/s);
    if (m) rest = m[2];
  }
  const word = rest.match(/^[^\s'"]+/)?.[0] ?? "";
  const base = word.split("/").pop() ?? "";
  return base;
}

export function shouldBlock(command: string): "grep" | "find" | undefined {
  for (const segment of segmentsOf(command)) {
    const word = commandWord(segment);
    if (word === "grep" || word === "egrep" || word === "fgrep") return "grep";
    if (word === "find") return "find";
  }
  return undefined;
}

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event) => {
    if (event.toolName !== "bash") return undefined;
    const command = (event.input as { command?: unknown }).command;
    if (typeof command !== "string") return undefined;

    const hit = shouldBlock(command);
    if (hit === "grep") {
      return {
        block: true,
        reason:
          "Use `rg` (ripgrep) instead of `grep`/`egrep`/`fgrep` — it is installed and on PATH. " +
          "Retry the same search with `rg`. Only if `rg` genuinely cannot express this query, " +
          "explain why and retry.",
      };
    }
    if (hit === "find") {
      return {
        block: true,
        reason:
          "Use `fd` instead of `find` — it is installed and on PATH. " +
          "Retry the same lookup with `fd`. Only if `fd` genuinely cannot express this query, " +
          "explain why and retry.",
      };
    }
    return undefined;
  });
}
