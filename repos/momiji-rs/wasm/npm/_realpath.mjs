/**
 * Shared real-case path canonicalization (Windows & macOS), keeping symlinks
 * unresolved to match `canonicalize_fs_path` in `core/src/importer.rs`.
 *
 * Uses `createRequire("node:fs")` (not a static `node:fs` ESM import) so
 * `_nativecore.mjs` and `cli.mjs` preserve their startup-latency guard (#272).
 */

import { createRequire } from "node:module";
import * as nodePath from "node:path";

const require_ = createRequire(import.meta.url);
const { lstatSync, readdirSync, realpathSync } = require_("node:fs");

const IS_WINDOWS = process.platform === "win32";
const COULD_BE_CASE_INSENSITIVE = IS_WINDOWS || process.platform === "darwin";

function tryLstat(p, bigint = false) {
  try {
    return lstatSync(p, { throwIfNoEntry: false, bigint });
  } catch {
    // Node throws ENOTDIR/EACCES/ENAMETOOLONG even with `throwIfNoEntry: false`.
    return null;
  }
}

function uppercaseWindowsDrive(s) {
  if (s.length >= 2 && s[1] === ":" && s[0] >= "a" && s[0] <= "z") {
    return s[0].toUpperCase() + s.slice(1);
  }
  return s;
}

function singleCodePointUpper(cp) {
  const up = String.fromCodePoint(cp).toUpperCase();
  const first = up.codePointAt(0);
  return up.length === (first > 0xffff ? 2 : 1) ? first : -1;
}

function windowsNamesEqualIgnoreCase(a, b) {
  if (a === b) return true;
  let ia = 0;
  let ib = 0;
  while (ia < a.length && ib < b.length) {
    const ca = a.codePointAt(ia);
    const cb = b.codePointAt(ib);
    ia += ca > 0xffff ? 2 : 1;
    ib += cb > 0xffff ? 2 : 1;
    if (ca === cb) continue;
    if (ca < 0x80 && cb < 0x80) {
      const ua = ca >= 97 && ca <= 122 ? ca - 32 : ca;
      const ub = cb >= 97 && cb <= 122 ? cb - 32 : cb;
      if (ua !== ub) return false;
    } else if (ca >= 0x80 && cb >= 0x80) {
      const ua = singleCodePointUpper(ca);
      const ub = singleCodePointUpper(cb);
      if (ua < 0 || ua !== ub) return false;
    } else {
      return false;
    }
  }
  return ia === a.length && ib === b.length;
}

function findUniqueSymlinkMatch(dir, target) {
  let entries;
  try {
    entries = readdirSync(dir);
  } catch {
    return null;
  }
  if (entries.includes(target)) return target;
  if (!IS_WINDOWS) {
    const targetStat = tryLstat(nodePath.join(dir, target), true);
    if (!targetStat) return null;
    let matched = null;
    for (const name of entries) {
      const st = tryLstat(nodePath.join(dir, name), true);
      if (st && st.dev === targetStat.dev && st.ino === targetStat.ino) {
        if (matched !== null) return null;
        matched = name;
      }
    }
    return matched;
  }
  let matched = null;
  for (const name of entries) {
    if (windowsNamesEqualIgnoreCase(name, target)) {
      if (matched !== null) return null;
      matched = name;
    }
  }
  return matched;
}

function realCasePath(inputPath, cache) {
  const chain = [];
  let cur = inputPath;
  let base;
  while (true) {
    const parent = nodePath.dirname(cur);
    const name = nodePath.basename(cur);
    if (!name || parent === cur) {
      base = cur;
      break;
    }
    if (chain.length > 0 && cache) {
      const hit = cache.get(cur);
      if (hit !== undefined) {
        base = hit;
        break;
      }
    }
    chain.push(cur);
    cur = parent;
  }
  if (chain.length === 0) return base;

  const n = chain.length;
  const names = new Array(n).fill(null);
  const isSym = new Array(n).fill(false);
  const exists = new Array(n).fill(false);
  let realHint = null;

  for (let i = 0; i < n; i++) {
    const p = chain[i];
    const st = tryLstat(p, false);
    if (!st) {
      realHint = null;
      continue;
    }
    if (st.isSymbolicLink()) {
      isSym[i] = true;
      exists[i] = true;
      realHint = null;
      continue;
    }
    exists[i] = true;
    let rp = realHint;
    realHint = null;
    if (rp === null) {
      try {
        rp = realpathSync.native ? realpathSync.native(p) : realpathSync(p);
      } catch {
        rp = null;
      }
    }
    if (rp !== null) {
      const rn = nodePath.basename(rp);
      if (rn) names[i] = rn;
      const rpParent = nodePath.dirname(rp);
      realHint = rpParent !== rp ? rpParent : null;
    }
  }

  let out = base;
  for (let i = n - 1; i >= 0; i--) {
    const origName = nodePath.basename(chain[i]);
    const nextName = isSym[i]
      ? (findUniqueSymlinkMatch(out, origName) ?? origName)
      : (names[i] ?? origName);
    out = nodePath.join(out, nextName);
    if (i > 0 && exists[i] && cache) {
      cache.set(chain[i], out);
    }
  }
  return out;
}

/**
 * Resolve `path` to an absolute, lexically normalized filesystem path with real
 * on-disk casing on Windows and macOS, keeping symlinks unresolved.
 */
export function canonicalFsPath(path, cache = null) {
  let resolved = nodePath.resolve(path);
  if (IS_WINDOWS) resolved = uppercaseWindowsDrive(resolved);
  if (COULD_BE_CASE_INSENSITIVE) resolved = realCasePath(resolved, cache);
  return resolved;
}
