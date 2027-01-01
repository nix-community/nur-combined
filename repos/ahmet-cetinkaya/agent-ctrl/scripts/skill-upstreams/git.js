import { spawnSync } from "node:child_process";

const MAX_OUTPUT_BYTES = 512 * 1024 * 1024;
// Upstream repositories are untrusted: no hooks, no helper transports, no prompts.
const SAFE_CONFIG = ["-c", "core.hooksPath=/dev/null", "-c", "protocol.ext.allow=never"];

export function runGit(directory, args, { acceptedCodes = [0], input } = {}) {
  const outcome = spawnSync("git", ["-C", directory, ...SAFE_CONFIG, ...args], {
    env: { ...process.env, GIT_TERMINAL_PROMPT: "0" },
    input,
    maxBuffer: MAX_OUTPUT_BYTES,
  });
  if (outcome.error) throw outcome.error;
  if (!acceptedCodes.includes(outcome.status)) {
    throw new Error(`git ${args[0]} failed in ${directory}: ${outcome.stderr.toString().trim()}`);
  }
  return outcome;
}

export function git(directory, args, options) {
  return runGit(directory, args, options).stdout.toString();
}
