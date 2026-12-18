#!/usr/bin/env bun
// Lint SKILL.md frontmatter in the agent-ctrl catalog.
// Descriptions sit in every session's skill listing, so their length is a
// context cost. Limits follow the Agent Skills spec (1,024 hard) and the
// catalog target (300 warn, 400 error). Report-only unless --strict.
// Usage: bun scripts/lint-skills.js [--strict] [--quiet] [catalog-subpath...]
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const CATALOG_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const SKIPPED_DIRS = new Set([".git", ".agents", ".local", "node_modules", "evals"]);
const SPEC_MAX_CHARS = 1024;
const ERROR_CHARS = 400;
const WARN_CHARS = 300;
const BODY_WARN_LINES = 500;
const TRIGGER_PATTERN = /\buse (when|for|this|after|before|to)\b/i;
const FRONTMATTER_PATTERN = /^---\n([\s\S]*?)\n---\n?([\s\S]*)$/;
const DESCRIPTION_PATTERN = /^description:\s*([\s\S]*?)(?=^[A-Za-z_-]+:|(?![\s\S]))/m;
const KEYWORD_LIST_PATTERN = /(Trigger keywords?|Keywords?):/i;

function* findSkillFiles(directory) {
  const entries = readdirSync(directory, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
  if (entries.some((entry) => entry.isFile() && entry.name === "SKILL.md")) yield join(directory, "SKILL.md");
  for (const entry of entries) {
    if (entry.isDirectory() && !SKIPPED_DIRS.has(entry.name)) yield* findSkillFiles(join(directory, entry.name));
  }
}

function readDescription(frontmatter) {
  const match = DESCRIPTION_PATTERN.exec(frontmatter);
  if (!match) return "";
  const text = match[1].trim().replace(/^[>|][-+]?\s*/, "");
  return text.replace(/\s*\n\s*/g, " ").trim().replace(/^["']|["']$/g, "");
}

function describeLength(length) {
  if (length > SPEC_MAX_CHARS) return ["error", `description ${length} > spec ${SPEC_MAX_CHARS}`];
  if (length > ERROR_CHARS) return ["error", `description ${length} > ${ERROR_CHARS}`];
  if (length > WARN_CHARS) return ["warn", `description ${length} > ${WARN_CHARS}`];
  return null;
}

function checkSkill(path) {
  const match = FRONTMATTER_PATTERN.exec(readFileSync(path, "utf8"));
  if (!match) return { findings: [["error", "no frontmatter"]], length: 0 };
  const description = readDescription(match[1]);
  const bodyLines = match[2].split("\n").length;
  const findings = [];
  if (!description) findings.push(["error", "empty description"]);
  const lengthFinding = description && describeLength(description.length);
  if (lengthFinding) findings.push(lengthFinding);
  if (description && !TRIGGER_PATTERN.test(description)) findings.push(["warn", "no 'Use when/for/this' trigger"]);
  if (KEYWORD_LIST_PATTERN.test(description)) findings.push(["warn", "keyword list in description"]);
  if (bodyLines > BODY_WARN_LINES) findings.push(["warn", `body ${bodyLines} lines > ${BODY_WARN_LINES}`]);
  return { findings, length: description.length };
}

function main(argv) {
  const isStrict = argv.includes("--strict");
  const isQuiet = argv.includes("--quiet");
  const subpaths = argv.filter((argument) => !argument.startsWith("--"));
  const roots = subpaths.length ? subpaths.map((subpath) => join(CATALOG_ROOT, subpath)) : [CATALOG_ROOT];
  const counts = { error: 0, warn: 0 };
  let skillCount = 0;
  let descriptionChars = 0;
  for (const root of roots) {
    for (const path of findSkillFiles(root)) {
      const { findings, length } = checkSkill(path);
      skillCount += 1;
      descriptionChars += length;
      for (const [severity, message] of findings) {
        counts[severity] += 1;
        if (!isQuiet) console.log(`${severity}: ${relative(CATALOG_ROOT, dirname(path))}: ${message}`);
      }
    }
  }
  console.log(`skills=${skillCount} description_chars=${descriptionChars} errors=${counts.error} warnings=${counts.warn}`);
  return isStrict && counts.error ? 1 : 0;
}

process.exit(main(process.argv.slice(2)));
