import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';

const HEADER_FIELDS_OFFSET = 4;
const JSON_HEADER_OFFSET = 16;
const PAYLOAD_RELATIVE_OFFSET = 8;

// Force the FLUXER_DISABLE_UPDATE_CHECK resolver to return true so the app
// treats itself as package-managed and never runs its self-updater.
const NEEDLE = /return [^;{}]*FLUXER_DISABLE_UPDATE_CHECK[^;{}]*/;
const REPLACEMENT = 'return!0';

function* walkFiles(files, parent = '') {
  for (const [name, entry] of Object.entries(files)) {
    const path = `${parent}/${name}`;
    if (entry.files) yield* walkFiles(entry.files, path);
    else if (entry.offset !== undefined) yield { path, entry };
  }
}

function sha256(buffer) {
  const hash = createHash('sha256');

  hash.update(buffer);

  return hash.digest('hex');
}

function patch(path) {
  const data = readFileSync(path);

  const headerSize = data.readUInt32LE(HEADER_FIELDS_OFFSET);
  const jsonSize = data.readUInt32LE(HEADER_FIELDS_OFFSET + 8);
  const header = JSON.parse(data.subarray(JSON_HEADER_OFFSET, JSON_HEADER_OFFSET + jsonSize).toString('utf8'));
  const payloadOffset = PAYLOAD_RELATIVE_OFFSET + headerSize;

  const matches = [];

  for (const { path: filePath, entry } of walkFiles(header.files)) {
    const offset = payloadOffset + Number(entry.offset);
    const size = Number(entry.size);

    const content = data.subarray(offset, offset + size);
    const found = NEEDLE.exec(content.toString('latin1'));
    if (found) matches.push({ filePath, entry, offset, content, found });
  }

  if (matches.length !== 1) throw new Error(`expected exactly one file containing the updater check, found ${matches.length}`);

  const { filePath, entry, offset, content, found } = matches[0];

  if (REPLACEMENT.length > found[0].length) throw new Error('updater patch changes bundle length');

  const patched = Buffer.from(content);

  Buffer.from(REPLACEMENT.padEnd(found[0].length, ' '), 'latin1').copy(patched, found.index);

  if (!entry.integrity) throw new Error(`no integrity data for ${filePath}`);

  entry.integrity.hash = sha256(patched);
  entry.integrity.blocks = [];

  for (let i = 0; i < patched.length; i += entry.integrity.blockSize)
    entry.integrity.blocks.push(sha256(patched.subarray(i, i + entry.integrity.blockSize)));

  const encodedHeader = Buffer.from(JSON.stringify(header), 'utf8');
  if (encodedHeader.length !== jsonSize) throw new Error(`header size changed after patch (${jsonSize} -> ${encodedHeader.length})`);

  const patchedData = Buffer.from(data);

  encodedHeader.copy(patchedData, JSON_HEADER_OFFSET);

  patched.copy(patchedData, offset);

  writeFileSync(path, patchedData);

  console.log(`patched updater check in ${filePath}`);
}

const [app] = process.argv.slice(2);
if (!app) {
  console.error(`usage: ${process.argv[1]} <path-to-app.asar>`);
  process.exit(2);
}

patch(app);
