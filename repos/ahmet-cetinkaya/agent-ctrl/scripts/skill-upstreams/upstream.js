// Read-only access to upstream repositories through bare mirrors.
// Files are read as git objects and never checked out, so nothing from upstream can run.
import { existsSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { git, runGit } from "./git.js";
import { escapeInvisible, findInvisible } from "./invisible.js";

export const WORK_DIR = ".local/skill-upstreams";
export const HEAD_REF = "refs/upstream/head";
const REVISION_PATTERN = /^\w[\w./-]*$/;
// Names that would leave the work folder, configure git, or load as instructions of an agent.
// .gitattributes could hide text from the diff, for example with "* ident".
const REFUSED_NAME_PATTERN = /(^|\/)(\.{0,2}|\.git[^/]*|\.claude|(claude|agents|gemini)(\.local)?\.md)(\/|$)/i;
const LICENSE_FILE_PATTERN = /^(licen[sc]e|copying|notice)/i;
const REGULAR_FILE_MODES = new Set(["100644", "100755"]);

export function fetchMirror(catalogRoot, sourceName, repo) {
  const mirror = join(catalogRoot, WORK_DIR, "mirrors", `${sourceName}.git`);
  if (!existsSync(mirror)) createMirror(mirror, repo);
  if (git(mirror, ["config", "remote.origin.url"]).trim() !== repo) throw new Error(`${mirror} belongs to another repository`);
  git(mirror, ["fetch", "--quiet", "--no-write-fetch-head", "origin", `+HEAD:${HEAD_REF}`, "+refs/tags/*:refs/tags/*"]);
  return mirror;
}

// The blob filter downloads file contents only when a file is read.
function createMirror(mirror, repo) {
  mkdirSync(mirror, { recursive: true });
  git(mirror, ["init", "--quiet", "--bare"]);
  git(mirror, ["config", "remote.origin.url", repo]);
  git(mirror, ["config", "remote.origin.promisor", "true"]);
  git(mirror, ["config", "remote.origin.partialclonefilter", "blob:none"]);
}

export function resolveCommit(mirror, revision = HEAD_REF) {
  if (!REVISION_PATTERN.test(revision)) throw new Error(`"${revision}" is not a revision`);
  const outcome = runGit(mirror, ["rev-parse", "--verify", "--quiet", `${revision}^{commit}`], { acceptedCodes: [0, 1, 128] });
  if (outcome.status !== 0) throw new Error(`commit ${revision} is not in the upstream repository`);
  return outcome.stdout.toString().trim();
}

// Maps each local file name of a skill to its upstream object at one commit.
export function readUpstreamFiles(mirror, commit, entry) {
  const prefix = entry.path ? `${entry.path}/` : "";
  const pathspec = entry.path ? ["--", entry.path] : [];
  const listing = git(mirror, ["ls-tree", "-r", "-z", "--full-tree", commit, ...pathspec]);
  const upstreamFiles = new Map();
  for (const line of listing.split("\0").filter(Boolean)) {
    const nameStart = line.indexOf("\t") + 1;
    const details = line.slice(0, nameStart - 1);
    const path = line.slice(nameStart);
    const [mode, , blob] = details.split(" ");
    upstreamFiles.set(path.slice(prefix.length), { mode, blob });
  }
  const localFiles = entry.files ? selectMappedFiles(upstreamFiles, entry.files) : upstreamFiles;
  for (const path of localFiles.keys()) refuseUnsafeName(path);
  return localFiles;
}

function refuseUnsafeName(path) {
  if (REFUSED_NAME_PATTERN.test(path) || /[\t\n]/.test(path) || findInvisible(path).length) {
    throw new Error(`upstream holds a refused file name, import it by hand: ${escapeInvisible(path)}`);
  }
}

function selectMappedFiles(upstreamFiles, fileMap) {
  const mapped = Object.entries(fileMap).filter(([, upstreamPath]) => upstreamFiles.has(upstreamPath));
  return new Map(mapped.map(([localPath, upstreamPath]) => [localPath, upstreamFiles.get(upstreamPath)]));
}

export function readContent(mirror, path, file) {
  if (!REGULAR_FILE_MODES.has(file.mode)) throw new Error(`${path} is a link or a submodule upstream; import it by hand`);
  return runGit(mirror, ["cat-file", "blob", file.blob]).stdout;
}

export function listChangedLicenses(mirror, from, to) {
  return git(mirror, ["diff-tree", "--name-only", "-z", from, to]).split("\0").filter((path) => LICENSE_FILE_PATTERN.test(path)).map(escapeInvisible);
}

export function listCommits(mirror, from, to, entry) {
  const prefix = entry.path ? `${entry.path}/` : "";
  const paths = entry.files ? Object.values(entry.files).map((path) => prefix + path) : [entry.path];
  return git(mirror, ["log", "--format=%h %cs %s", `${from}..${to}`, "--", ...paths]).split("\n").filter(Boolean).map(escapeInvisible);
}
