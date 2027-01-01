// Finds skills written here whose facts were last compared with their sources too long ago.
// A file opts in with a line "Facts checked: YYYY-MM-DD".
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { listCatalogFiles } from "./manifest.js";

const MAX_AGE_MONTHS = 6;
const DAY_IN_MS = 24 * 60 * 60 * 1000;
const CHECK_DATE_PATTERN = /^Facts checked:\s*(.*?)\s*$/m;
const ISO_DATE_PATTERN = /^\d{4}-\d{2}-\d{2}$/;

export function findStaleFacts(catalogRoot, manifest, today = new Date()) {
  const skills = Object.keys(manifest.skills).filter((skill) => manifest.skills[skill].origin !== "copy");
  const limit = monthsBefore(today, MAX_AGE_MONTHS);
  // One day of slack for a local date that is ahead of UTC.
  const tomorrow = toIsoDate(new Date(today.getTime() + DAY_IN_MS));
  return skills.flatMap((skill) => listCatalogFiles(catalogRoot, skill)).filter((path) => path.endsWith(".md")).flatMap((path) => {
    const [, checkedOn] = CHECK_DATE_PATTERN.exec(readFileSync(join(catalogRoot, path), "utf8")) ?? [];
    if (checkedOn === undefined) return [];
    if (!isDate(checkedOn)) return [`${path}: "${checkedOn}" is not a date`];
    if (checkedOn > tomorrow) return [`${path}: facts checked ${checkedOn}, a date in the future`];
    return checkedOn < limit ? [`${path}: facts checked ${checkedOn}, older than ${MAX_AGE_MONTHS} months`] : [];
  });
}

function isDate(text) {
  return ISO_DATE_PATTERN.test(text) && !Number.isNaN(Date.parse(text));
}

function monthsBefore(date, months) {
  const earlier = new Date(date);
  earlier.setUTCMonth(earlier.getUTCMonth() - months);
  return toIsoDate(earlier);
}

function toIsoDate(date) {
  return date.toISOString().slice(0, "YYYY-MM-DD".length);
}
