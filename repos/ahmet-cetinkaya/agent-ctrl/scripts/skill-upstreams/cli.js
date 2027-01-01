#!/usr/bin/env bun
// Follows the upstream of each copied skill. sources.json says where a skill comes from.
// Nothing from upstream lands in the catalog without a review digest and a reviewer.
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { check } from "./check.js";
import { applyUpdate, prepareUpdate, reviewUpdate } from "./update.js";

const CATALOG_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const USAGE = `Usage: bun scripts/skill-upstreams/cli.js <command>
  check [skill...]                  what changed upstream since our commit, and which facts of
                                    our own skills are old; changes no skill
  update <skill> [--to <revision>]  merge upstream into a work folder and write the diffs
  review <skill>                    rewrite the diffs and the digest after an edit in merged/
  apply <skill> --digest <digest> --reviewed-by <name>
                                    copy the reviewed result into the catalog; no commit
<skill> is the folder of a skill, for example profiles/frontend/skills/unslop, or the file of
an agent or a command, for example profiles/cpp/agents/cpp-reviewer.md.`;

function printCheck(skills) {
  const { findings, notes, staleFacts, problems, origins } = check(CATALOG_ROOT, skills);
  for (const { skill, status, detail, locallyChanged } of findings) {
    if (status === "current" && !skills.length) continue;
    const local = locallyChanged ? ` [${locallyChanged} files changed here]` : "";
    console.log(`${status}: ${skill}${detail ? `: ${detail}` : ""}${local}`);
  }
  for (const note of notes) console.log(`note: ${note}`);
  for (const stale of staleFacts) console.log(`stale: ${stale}`);
  for (const problem of problems) console.log(`list: ${problem}`);
  const total = (status) => findings.filter((finding) => finding.status === status).length;
  console.log(["current", "changed", "gone", "failed"].map((status) => `${status}=${total(status)}`).join(" "), `stale=${staleFacts.length}`);
  console.log(`origins: ${Object.entries(origins).map(([origin, count]) => `${origin}=${count}`).join(" ")}`);
  return problems.length || total("failed") ? 1 : 0;
}

function printReview({ folder, conflicts, keptOurs }) {
  console.log(`Prepared in ${folder}`);
  if (conflicts.length) console.log(`Conflicts in merged/: ${conflicts.join(", ")}`);
  if (keptOurs.length) console.log(`Our version kept, decide by hand: ${keptOurs.join(", ")}`);
  console.log("Next: read REVIEW.md, upstream.diff and result.diff there. The digest for apply is in REVIEW.md.");
  return 0;
}

function printApply(skill, options) {
  const { record, note } = applyUpdate(CATALOG_ROOT, skill, options);
  console.log(`Applied to ${skill}. Nothing was committed and no live copy changed.`);
  if (record) console.log(`Also update the commit and date in ${record}`);
  if (note) console.log(`Note: ${note}`);
  return 0;
}

function main(argv) {
  const { values, positionals } = parseArgs({
    args: argv,
    allowPositionals: true,
    options: { to: { type: "string" }, digest: { type: "string" }, "reviewed-by": { type: "string" } },
  });
  const [command, ...skills] = positionals.map((argument) => argument.replace(/\/+$/, ""));
  if (command === "check") return printCheck(skills);
  if (skills.length === 1) {
    const [skill] = skills;
    if (command === "update") return printReview(prepareUpdate(CATALOG_ROOT, skill, values.to));
    if (command === "review") return printReview(reviewUpdate(CATALOG_ROOT, skill));
    if (command === "apply") return printApply(skill, { digest: values.digest, reviewer: values["reviewed-by"] });
  }
  console.error(USAGE);
  return 2;
}

try {
  process.exitCode = main(process.argv.slice(2));
} catch (error) {
  console.error(`error: ${error.message}`);
  process.exitCode = 1;
}
