// The one machine-readable record of where each catalog skill comes from.
// An entry is a skill folder, or the single Markdown file of an agent or a command.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { git } from "./git.js";

const PROFILE_FILE_PATHSPECS = [":(glob)profiles/*/agents/*.md", ":(glob)profiles/*/commands/*.md"];
export const MANIFEST_PATH = "scripts/skill-upstreams/sources.json";
// copy: taken from a proven upstream commit; the only origin that can be updated.
// composed: rewritten here from several sources named in its record.
// own: written for this catalog. unknown: the origin could not be proven.
export const ORIGINS = ["copy", "composed", "own", "unknown"];
const COPY_FIELDS = ["source", "path", "commit", "imported"];
const FULL_COMMIT_PATTERN = /^[0-9a-f]{40}$/;
const REPO_PATTERN = /^https:\/\//;

export function loadManifest(catalogRoot) {
  return JSON.parse(readFileSync(join(catalogRoot, MANIFEST_PATH), "utf8"));
}

// One line per skill keeps the diff of an update to a single line.
export function saveManifest(catalogRoot, manifest) {
  const sections = Object.entries(manifest).map(([name, entries]) => {
    const lines = Object.keys(entries).sort().map((key) => `    ${JSON.stringify(key)}: ${toSpacedJson(entries[key])}`);
    return `  ${JSON.stringify(name)}: {\n${lines.join(",\n")}\n  }`;
  });
  writeFileSync(join(catalogRoot, MANIFEST_PATH), `{\n${sections.join(",\n")}\n}\n`);
}

function toSpacedJson(fields) {
  const pairs = Object.entries(fields).map(([key, value]) => {
    const text = value && typeof value === "object" ? toSpacedJson(value) : JSON.stringify(value);
    return `${JSON.stringify(key)}: ${text}`;
  });
  return `{${pairs.join(", ")}}`;
}

export function listCatalogFiles(catalogRoot, ...pathspecs) {
  const listing = git(catalogRoot, ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", ...pathspecs]);
  return [...new Set(listing.split("\0").filter(Boolean))].filter((path) => existsSync(join(catalogRoot, path)));
}

// Gives a single file the same shape as a folder: the folder that holds it, with only that file mapped.
export function locateCopy(skill, entry) {
  if (!isSingleFile(skill)) return { ...entry, root: skill };
  const upstreamFolder = dirname(entry.path);
  return {
    ...entry,
    root: dirname(skill),
    path: upstreamFolder === "." ? "" : upstreamFolder,
    files: { [basename(skill)]: basename(entry.path) },
  };
}

function isSingleFile(skill) {
  return skill.endsWith(".md");
}

// Tracked files are never reported, also when a pattern matches them.
export function findIgnoredPaths(catalogRoot, paths) {
  const listing = git(catalogRoot, ["check-ignore", "-z", "--stdin"], { input: paths.join("\0"), acceptedCodes: [0, 1] });
  return listing.split("\0").filter(Boolean);
}

export function listSkillDirs(catalogRoot) {
  return listCatalogFiles(catalogRoot, ":(glob)**/SKILL.md").map(dirname).sort();
}

// The agents and commands at the catalog root are written here and stay outside the list.
function listTrackedItems(catalogRoot) {
  return [...listSkillDirs(catalogRoot), ...listCatalogFiles(catalogRoot, ...PROFILE_FILE_PATHSPECS)];
}

export function findManifestProblems(catalogRoot, manifest) {
  const trackedItems = new Set(listTrackedItems(catalogRoot));
  const problems = [...trackedItems]
    .filter((skill) => !manifest.skills[skill])
    .map((skill) => `${skill}: no entry; prove the origin or record it as "unknown"`);
  for (const [skill, entry] of Object.entries(manifest.skills)) {
    if (!trackedItems.has(skill)) problems.push(`${skill}: entry without a skill or a file`);
    problems.push(...findEntryProblems(manifest, entry).map((problem) => `${skill}: ${problem}`));
    if (entry.record && !existsSync(join(catalogRoot, entry.record))) problems.push(`${skill}: record ${entry.record} is missing`);
  }
  for (const [name, source] of Object.entries(manifest.sources)) {
    if (!REPO_PATTERN.test(source.repo ?? "")) problems.push(`source ${name}: repo must be an https URL`);
    if (!source.license) problems.push(`source ${name}: no license`);
  }
  return problems;
}

function findEntryProblems(manifest, entry) {
  if (!ORIGINS.includes(entry.origin)) return [`origin "${entry.origin}" is not one of ${ORIGINS.join(", ")}`];
  if (entry.origin !== "copy") return [];
  const problems = COPY_FIELDS.filter((field) => typeof entry[field] !== "string").map((field) => `no ${field}`);
  if (!manifest.sources[entry.source]) problems.push(`source "${entry.source}" is not listed`);
  if (!FULL_COMMIT_PATTERN.test(entry.commit ?? "")) problems.push("commit is not a full sha");
  return problems;
}
