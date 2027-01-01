// Compares each copied skill with its upstream. Changes nothing in the catalog.
import { findStaleFacts } from "./facts.js";
import { git } from "./git.js";
import { findManifestProblems, listCatalogFiles, loadManifest, locateCopy } from "./manifest.js";
import { fetchMirror, readUpstreamFiles, resolveCommit } from "./upstream.js";

const SHORT_SHA_LENGTH = 8;

export function check(catalogRoot, selectedSkills = [], openMirror = fetchMirror) {
  const manifest = loadManifest(catalogRoot);
  const findings = [];
  for (const [sourceName, skills] of groupCopiesBySource(manifest, selectedSkills)) {
    findings.push(...checkSource(catalogRoot, manifest, sourceName, skills, openMirror));
  }
  return {
    findings,
    notes: listNotes(manifest, findings),
    staleFacts: findStaleFacts(catalogRoot, manifest),
    problems: findManifestProblems(catalogRoot, manifest),
    origins: countOrigins(manifest),
  };
}

function groupCopiesBySource(manifest, selectedSkills) {
  const groups = new Map();
  for (const [skill, entry] of Object.entries(manifest.skills)) {
    if (entry.origin !== "copy" || (selectedSkills.length && !selectedSkills.includes(skill))) continue;
    if (!groups.has(entry.source)) groups.set(entry.source, []);
    groups.get(entry.source).push(skill);
  }
  return groups;
}

// A note says what the comparison does not cover, so "current" is never read as more than it is.
function listNotes(manifest, findings) {
  return findings.filter(({ skill }) => manifest.skills[skill].note).map(({ skill }) => `${skill}: ${manifest.skills[skill].note}`);
}

function countOrigins(manifest) {
  const counts = {};
  for (const { origin } of Object.values(manifest.skills)) counts[origin] = (counts[origin] ?? 0) + 1;
  return counts;
}

// An unreachable source is a finding, so the other sources are still checked.
function checkSource(catalogRoot, manifest, sourceName, skills, openMirror) {
  try {
    const mirror = openMirror(catalogRoot, sourceName, manifest.sources[sourceName].repo);
    const head = resolveCommit(mirror);
    return skills.map((skill) => checkSkill(catalogRoot, mirror, head, skill, locateCopy(skill, manifest.skills[skill])));
  } catch (error) {
    return skills.map((skill) => ({ skill, status: "failed", detail: error.message }));
  }
}

function checkSkill(catalogRoot, mirror, head, skill, entry) {
  try {
    const base = readUpstreamFiles(mirror, resolveCommit(mirror, entry.commit), entry);
    const upstream = readUpstreamFiles(mirror, head, entry);
    const locallyChanged = countLocalChanges(catalogRoot, entry.root, base);
    const range = `${entry.commit.slice(0, SHORT_SHA_LENGTH)}..${head.slice(0, SHORT_SHA_LENGTH)}`;
    if (upstream.size === 0) return { skill, status: "gone", detail: `not upstream any more, ${range}`, locallyChanged };
    const changes = describeChanges(base, upstream);
    return { skill, status: changes ? "changed" : "current", detail: changes && `${changes}, ${range}`, locallyChanged };
  } catch (error) {
    return { skill, status: "failed", detail: error.message };
  }
}

function describeChanges(base, upstream) {
  const added = [...upstream.keys()].filter((path) => !base.has(path)).length;
  const removed = [...base.keys()].filter((path) => !upstream.has(path)).length;
  const modified = [...upstream].filter(([path, file]) => base.has(path) && !isSameFile(base.get(path), file)).length;
  const counts = { modified, added, removed };
  return Object.keys(counts).filter((kind) => counts[kind]).map((kind) => `${counts[kind]} ${kind}`).join(", ");
}

function isSameFile(first, second) {
  return first.blob === second.blob && first.mode === second.mode;
}

function countLocalChanges(catalogRoot, root, base) {
  const present = new Set(listCatalogFiles(catalogRoot, root));
  const copied = [...base.keys()].filter((path) => present.has(`${root}/${path}`));
  if (copied.length === 0) return base.size;
  const hashes = git(catalogRoot, ["hash-object", "--no-filters", "--", ...copied.map((path) => `${root}/${path}`)]).trim().split("\n");
  const modified = copied.filter((path, index) => hashes[index] !== base.get(path).blob).length;
  return modified + base.size - copied.length;
}
