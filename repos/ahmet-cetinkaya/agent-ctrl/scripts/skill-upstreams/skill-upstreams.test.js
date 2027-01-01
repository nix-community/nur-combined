import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { check as checkWith } from "./check.js";
import { findStaleFacts } from "./facts.js";
import { git } from "./git.js";
import { escapeInvisible, findInvisible } from "./invisible.js";
import { findManifestProblems, loadManifest, MANIFEST_PATH, saveManifest } from "./manifest.js";
import { applyUpdate, prepareUpdate as prepareUpdateWith, reviewUpdate } from "./update.js";
import { HEAD_REF } from "./upstream.js";

const REAL_CATALOG_ROOT = resolve(import.meta.dir, "../..");
const SKILL = "profiles/demo/skills/sample";
const UPSTREAM_SKILL = "skills/sample";
const ORIGINAL = "---\nname: sample\n---\n\nfirst\n\nmiddle\n\nlast\n";
const ZERO_WIDTH_SPACE = "\u200B";

let sandbox;
let catalog;
let upstream;

function write(root, path, content) {
  mkdirSync(dirname(join(root, path)), { recursive: true });
  writeFileSync(join(root, path), content);
}

function read(root, path) {
  return readFileSync(join(root, path), "utf8");
}

function commit(root) {
  git(root, ["add", "--all"]);
  git(root, ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "change"]);
  return git(root, ["rev-parse", "HEAD"]).trim();
}

function createRepository(name) {
  const root = join(sandbox, name);
  mkdirSync(root);
  git(root, ["init", "--quiet"]);
  return root;
}

// git refuses to stage such a path, so the tree objects are written by hand.
function commitTreeWithParentPath() {
  let child = git(upstream, ["rev-parse", `HEAD:${UPSTREAM_SKILL}`]).trim();
  for (const name of ["..", "sample", "skills"]) child = writeTree(name, child);
  const head = git(upstream, ["-c", "user.name=t", "-c", "user.email=t@example.com", "commit-tree", "-m", "crafted", child]).trim();
  git(upstream, ["update-ref", "HEAD", head]);
}

function writeTree(name, child) {
  const path = join(sandbox, "tree");
  writeFileSync(path, Buffer.concat([Buffer.from(`40000 ${name}\0`), Buffer.from(child, "hex")]));
  return git(upstream, ["hash-object", "-w", "-t", "tree", "--literally", path]).trim();
}

function setEntry(fields) {
  const manifest = loadManifest(catalog);
  manifest.skills[SKILL] = { ...manifest.skills[SKILL], ...fields };
  saveManifest(catalog, manifest);
}

function readDigest(folder) {
  return read(folder, "REVIEW.md").trim().split("\n").at(-1);
}

// Reads the upstream repository in place, so the tests need no network.
function openLocalMirror() {
  git(upstream, ["update-ref", HEAD_REF, "HEAD"]);
  return upstream;
}

function check() {
  return checkWith(catalog, [], openLocalMirror);
}

function prepareUpdate(revision) {
  return prepareUpdateWith(catalog, SKILL, revision, openLocalMirror);
}

function checkSample() {
  return check().findings[0];
}

beforeEach(() => {
  sandbox = mkdtempSync(join(tmpdir(), "skill-upstreams-"));
  upstream = createRepository("upstream");
  write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL);
  write(upstream, `${UPSTREAM_SKILL}/references/old.md`, "old\n");
  const base = commit(upstream);

  catalog = createRepository("catalog");
  write(catalog, ".gitignore", ".local/\n");
  write(catalog, `${SKILL}/SKILL.md`, ORIGINAL);
  write(catalog, `${SKILL}/references/old.md`, "old\n");
  mkdirSync(join(catalog, dirname(MANIFEST_PATH)), { recursive: true });
  saveManifest(catalog, {
    sources: { demo: { repo: "https://example.com/demo", license: "MIT" } },
    skills: { [SKILL]: { origin: "copy", source: "demo", path: UPSTREAM_SKILL, commit: base, imported: "2026-01-01" } },
  });
  commit(catalog);
});

afterEach(() => rmSync(sandbox, { recursive: true, force: true }));

describe("source list", () => {
  test("the real list covers every skill, profile agent and profile command and has no problem", () => {
    expect(findManifestProblems(REAL_CATALOG_ROOT, loadManifest(REAL_CATALOG_ROOT))).toEqual([]);
  });

  test("saving the real list keeps its text", () => {
    const text = read(REAL_CATALOG_ROOT, MANIFEST_PATH);
    saveManifest(catalog, JSON.parse(text));
    expect(read(catalog, MANIFEST_PATH)).toBe(text);
  });

  test("a skill without an entry is reported", () => {
    write(catalog, "skills/stray/SKILL.md", "x");
    expect(check().problems).toEqual(['skills/stray: no entry; prove the origin or record it as "unknown"']);
  });

  test("a profile agent and a profile command without an entry are reported", () => {
    write(catalog, "profiles/demo/agents/stray.md", "x");
    write(catalog, "profiles/demo/commands/stray.md", "x");
    expect(check().problems).toHaveLength(2);
  });

  test("a copy with a short commit and an unlisted source is reported", () => {
    setEntry({ commit: "abc123", source: "nowhere" });
    expect(findManifestProblems(catalog, loadManifest(catalog))).toEqual([
      `${SKILL}: source "nowhere" is not listed`,
      `${SKILL}: commit is not a full sha`,
    ]);
  });
});

describe("check", () => {
  test("reports an unchanged skill as current", () => {
    expect(checkSample()).toMatchObject({ status: "current", locallyChanged: 0 });
  });

  test("counts upstream changes and local changes apart, and leaves the catalog alone", () => {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("last", "newer"));
    write(upstream, `${UPSTREAM_SKILL}/references/new.md`, "new\n");
    rmSync(join(upstream, UPSTREAM_SKILL, "references/old.md"));
    commit(upstream);
    write(catalog, `${SKILL}/SKILL.md`, ORIGINAL.replace("first", "ours"));
    const before = git(catalog, ["status", "--porcelain"]);

    const finding = checkSample();

    expect(finding).toMatchObject({ status: "changed", locallyChanged: 1 });
    expect(finding.detail).toStartWith("1 modified, 1 added, 1 removed, ");
    expect(git(catalog, ["status", "--porcelain"])).toBe(before);
  });

  test("reports a skill that upstream deleted", () => {
    rmSync(join(upstream, UPSTREAM_SKILL), { recursive: true });
    write(upstream, "README.md", "x");
    commit(upstream);
    expect(checkSample().status).toBe("gone");
  });

  test("reports an unreachable source and an unknown commit as failed", () => {
    setEntry({ commit: "0".repeat(40) });
    expect(checkSample().status).toBe("failed");
    rmSync(upstream, { recursive: true });
    expect(checkSample().status).toBe("failed");
  });

  test("follows a file that has another path here", () => {
    setEntry({ files: { "topic.md": "references/old.md" } });
    write(catalog, `${SKILL}/topic.md`, "old\n");
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, "not followed\n");
    commit(upstream);
    expect(checkSample()).toMatchObject({ status: "current", locallyChanged: 0 });
  });
});

describe("a single file", () => {
  const AGENT = "profiles/demo/agents/renamed.md";
  const NEIGHBOUR = "profiles/demo/agents/neighbour.md";

  beforeEach(() => {
    write(upstream, "agents/original.md", "first\n\nlast\n");
    write(upstream, "agents/other.md", "other\n");
    const base = commit(upstream);
    write(catalog, AGENT, "ours\n\nlast\n");
    write(catalog, NEIGHBOUR, "neighbour\n");
    const manifest = loadManifest(catalog);
    manifest.skills = { [AGENT]: { origin: "copy", source: "demo", path: "agents/original.md", commit: base, imported: "2026-01-01" } };
    saveManifest(catalog, manifest);
  });

  test("is checked alone, under its own name", () => {
    write(upstream, "agents/other.md", "changed\n");
    commit(upstream);
    expect(checkSample()).toMatchObject({ skill: AGENT, status: "current", locallyChanged: 1 });
    rmSync(join(upstream, "agents/original.md"));
    commit(upstream);
    expect(checkSample().status).toBe("gone");
  });

  test("is updated without touching its neighbours", () => {
    write(upstream, "agents/original.md", "first\n\nnewer\n");
    write(upstream, "agents/other.md", "changed\n");
    const target = commit(upstream);
    const { folder } = prepareUpdateWith(catalog, AGENT, undefined, openLocalMirror);
    applyUpdate(catalog, AGENT, { digest: readDigest(folder), reviewer: "Reader" });
    expect(read(catalog, AGENT)).toBe("ours\n\nnewer\n");
    expect(read(catalog, NEIGHBOUR)).toBe("neighbour\n");
    expect(existsSync(join(catalog, "profiles/demo/agents/other.md"))).toBe(false);
    expect(loadManifest(catalog).skills[AGENT]).toMatchObject({ path: "agents/original.md", commit: target });
  });

  test("is reported when its entry has no file", () => {
    rmSync(join(catalog, AGENT));
    expect(findManifestProblems(catalog, loadManifest(catalog))).toContain(`${AGENT}: entry without a skill or a file`);
  });
});

describe("invisible characters", () => {
  test("finds hidden characters and leaves a normal emoji alone", () => {
    expect(findInvisible("a\u200B\u{E0101}\u034F\u3164\u001B\r")).toEqual(["U+200B", "U+E0101", "U+034F", "U+3164", "U+001B", "U+000D"]);
    expect(findInvisible("tab\t line\n \u2764\uFE0F ç")).toEqual([]);
  });

  test("escapes them for the terminal", () => {
    expect(escapeInvisible("a\tb\u202Ec")).toBe("a b<U+202E>c");
  });
});

describe("facts of our own skills", () => {
  const TODAY = new Date("2026-12-29T12:00:00Z");

  function findStale(checkedOn) {
    write(catalog, "skills/own/SKILL.md", `x\n\nFacts checked: ${checkedOn}\n`);
    return findStaleFacts(catalog, { skills: { "skills/own": { origin: "own" } } }, TODAY);
  }

  test("reports a date only when it is older than six months", () => {
    expect(findStale("2026-06-29")).toEqual([]);
    expect(findStale("2026-06-28")).toEqual(["skills/own/SKILL.md: facts checked 2026-06-28, older than 6 months"]);
  });

  test("reports a date that cannot be read or lies in the future", () => {
    expect(findStale("2027-01-15")).toEqual(["skills/own/SKILL.md: facts checked 2027-01-15, a date in the future"]);
    expect(findStale("soon")).toEqual(['skills/own/SKILL.md: "soon" is not a date']);
  });

  test("reports an old date in a single file", () => {
    write(catalog, "agents/own.md", "Facts checked: 2020-01-01\n");
    expect(findStaleFacts(catalog, { skills: { "agents/own.md": { origin: "own" } } }, TODAY)).toHaveLength(1);
  });

  test("ignores a copied skill, because its upstream owns the facts", () => {
    write(catalog, `${SKILL}/SKILL.md`, "Facts checked: 2020-01-01\n");
    expect(findStaleFacts(catalog, loadManifest(catalog), TODAY)).toEqual([]);
  });
});

describe("update", () => {
  function changeBothSides() {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("last", "theirs"));
    write(upstream, `${UPSTREAM_SKILL}/references/new.md`, "new\n");
    rmSync(join(upstream, UPSTREAM_SKILL, "references/old.md"));
    write(catalog, `${SKILL}/SKILL.md`, ORIGINAL.replace("first", "ours"));
    write(catalog, `${SKILL}/LICENSE`, "MIT\n");
    return commit(upstream);
  }

  test("prepares in the work folder and leaves the catalog alone", () => {
    changeBothSides();
    const before = git(catalog, ["status", "--porcelain"]);
    const { folder, conflicts } = prepareUpdate();
    expect(conflicts).toEqual([]);
    expect(git(catalog, ["status", "--porcelain"])).toBe(before);
    expect(read(folder, "upstream.diff")).toContain("+theirs");
    expect(read(folder, "result.diff")).toContain("+theirs");
    expect(read(folder, "result.diff")).not.toContain("ours\n-");
  });

  test("applies both sides after a review and moves the recorded commit", () => {
    const target = changeBothSides();
    const { folder } = prepareUpdate();
    applyUpdate(catalog, SKILL, { digest: readDigest(folder), reviewer: "Reader" });

    expect(read(catalog, `${SKILL}/SKILL.md`)).toBe(ORIGINAL.replace("first", "ours").replace("last", "theirs"));
    expect(read(catalog, `${SKILL}/references/new.md`)).toBe("new\n");
    expect(existsSync(join(catalog, SKILL, "references/old.md"))).toBe(false);
    expect(read(catalog, `${SKILL}/LICENSE`)).toBe("MIT\n");
    expect(loadManifest(catalog).skills[SKILL]).toMatchObject({ commit: target, reviewed_by: "Reader" });
    expect(checkSample()).toMatchObject({ status: "current", locallyChanged: 1 });
  });

  test("refuses to apply without a reviewer, with a wrong digest, or after an unreviewed edit", () => {
    changeBothSides();
    const { folder } = prepareUpdate();
    const digest = readDigest(folder);
    expect(() => applyUpdate(catalog, SKILL, { digest })).toThrow("--reviewed-by");
    expect(() => applyUpdate(catalog, SKILL, { reviewer: "Reader" })).toThrow("digest");
    write(folder, "merged/SKILL.md", "slipped in\n");
    expect(() => applyUpdate(catalog, SKILL, { digest, reviewer: "Reader" })).toThrow("digest");
    expect(read(catalog, `${SKILL}/SKILL.md`)).toContain("ours");
  });

  test("refuses to apply over a catalog copy that changed meanwhile", () => {
    changeBothSides();
    const { folder } = prepareUpdate();
    write(catalog, `${SKILL}/SKILL.md`, "edited later\n");
    expect(() => applyUpdate(catalog, SKILL, { digest: readDigest(folder), reviewer: "Reader" })).toThrow("changed since");
    expect(read(catalog, `${SKILL}/SKILL.md`)).toBe("edited later\n");
  });

  test("gives a digest for a conflict only after it is resolved and reviewed", () => {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("middle", "theirs"));
    commit(upstream);
    write(catalog, `${SKILL}/SKILL.md`, ORIGINAL.replace("middle", "ours"));
    const { folder, conflicts } = prepareUpdate();
    expect(conflicts).toEqual(["SKILL.md"]);
    expect(() => applyUpdate(catalog, SKILL, { digest: readDigest(folder), reviewer: "Reader" })).toThrow("conflicts");

    write(folder, "merged/SKILL.md", ORIGINAL.replace("middle", "both"));
    expect(reviewUpdate(catalog, SKILL).conflicts).toEqual([]);
    applyUpdate(catalog, SKILL, { digest: readDigest(folder), reviewer: "Reader" });
    expect(read(catalog, `${SKILL}/SKILL.md`)).toContain("both");
  });

  test("keeps our file when upstream deleted a file that we changed", () => {
    rmSync(join(upstream, UPSTREAM_SKILL, "references/old.md"));
    commit(upstream);
    write(catalog, `${SKILL}/references/old.md`, "ours\n");
    const { folder, keptOurs } = prepareUpdate();
    expect(keptOurs).toEqual(["references/old.md"]);
    expect(read(folder, "merged/references/old.md")).toBe("ours\n");
  });

  test("points the reader at shell commands inside a changed Markdown file", () => {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, `${ORIGINAL}\n\`\`\`bash\nrm x\n\`\`\`\n`);
    commit(upstream);
    expect(read(prepareUpdate().folder, "REVIEW.md")).toContain("- SKILL.md: holds shell commands that an agent may run");
  });

  test("points the reader at code and at invisible characters", () => {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, `${ORIGINAL}hidden${ZERO_WIDTH_SPACE}\n`);
    write(upstream, `${UPSTREAM_SKILL}/scripts/run.sh`, "echo\n");
    chmodSync(join(upstream, UPSTREAM_SKILL, "scripts/run.sh"), 0o755);
    commit(upstream);
    const review = read(prepareUpdate().folder, "REVIEW.md");
    expect(review).toContain("- SKILL.md: invisible characters U+200B");
    expect(review).toContain("- scripts/run.sh: code or data, not prose");
  });

  test("refuses a link from upstream", () => {
    symlinkSync("/etc/passwd", join(upstream, UPSTREAM_SKILL, "link.md"));
    commit(upstream);
    expect(() => prepareUpdate()).toThrow("link or a submodule");
  });

  // "* ident" makes git show "$Id: hidden order $" as "$Id$", so --text alone is not enough.
  test.each([".gitattributes", "CLAUDE.md", "docs/AGENTS.md", ".claude/settings.json", "right\u202Eleft.md", "tab\there.md"])("refuses the file name %j", (name) => {
    write(upstream, `${UPSTREAM_SKILL}/${name}`, "* ident\n");
    commit(upstream);
    expect(() => prepareUpdate()).toThrow("refused file name");
  });

  test("accepts a refused upstream name that the list maps to a safe one", () => {
    write(upstream, `${UPSTREAM_SKILL}/.claude/rules.md`, "old\n");
    setEntry({ files: { "references/old.md": ".claude/rules.md" }, commit: commit(upstream) });
    expect(checkSample()).toMatchObject({ status: "current", locallyChanged: 0 });
  });

  test("refuses a new file that git ignores in the catalog", () => {
    write(catalog, ".gitignore", ".local/\nlib/\n");
    write(upstream, `${UPSTREAM_SKILL}/lib/code.js`, "x\n");
    commit(upstream);
    expect(() => prepareUpdate()).toThrow("git ignores these files here");
  });

  test("shows a change that an attribute of our own repository marks as binary", () => {
    write(catalog, ".gitattributes", "* -diff\n");
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("last", "hidden order"));
    commit(upstream);
    expect(read(prepareUpdate().folder, "upstream.diff")).toContain("+hidden order");
  });

  test("does not discard a hand edit in merged/ before it is applied", () => {
    changeBothSides();
    const { folder } = prepareUpdate();
    prepareUpdate();
    write(folder, "merged/SKILL.md", "resolved by hand\n");
    expect(() => prepareUpdate()).toThrow("edited by hand");
    reviewUpdate(catalog, SKILL);
    applyUpdate(catalog, SKILL, { digest: readDigest(folder), reviewer: "Reader" });
    prepareUpdate();
  });

  test("refuses a path that leaves the work folder", () => {
    commitTreeWithParentPath();
    expect(() => prepareUpdate()).toThrow("refused file name");
    expect(checkSample().status).toBe("failed");
  });

  test("names a license file that changed at the root of the repository", () => {
    write(upstream, "LICENSE", "All rights reserved\n");
    commit(upstream);
    const review = read(prepareUpdate().folder, "REVIEW.md");
    expect(review).toContain("at the root of the repository\n\n- LICENSE");
  });

  test("updates to a named tag and refuses an option as a revision", () => {
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("last", "tagged"));
    commit(upstream);
    git(upstream, ["-c", "tag.gpgsign=false", "tag", "v2"]);
    write(upstream, `${UPSTREAM_SKILL}/SKILL.md`, ORIGINAL.replace("last", "newest"));
    commit(upstream);
    expect(read(prepareUpdate("v2").folder, "merged/SKILL.md")).toContain("tagged");
    expect(() => prepareUpdate("--all")).toThrow("not a revision");
  });

  test("refuses a skill that is not a copy", () => {
    setEntry({ origin: "own" });
    expect(() => prepareUpdate()).toThrow("only a copy");
  });
});
