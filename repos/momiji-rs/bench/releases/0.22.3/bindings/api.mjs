// Copy this runner beside the node_modules containing the three packages.
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

const [engine, mode, filename] = process.argv.slice(2);
const [name, call] = engine.split("/");
const packages = {
  native: "sasso/native",
  size: "sasso",
  speed: "sasso/speed",
  dart: "sass",
  embedded: "sass-embedded",
  compiler: "sass-embedded",
};
const source = readFileSync(filename, "utf8");
const api = await import(packages[name]);
const async = call === "async";
const compiler = name === "compiler" ? (async ? await api.initAsyncCompiler() : api.initCompiler()) : api;
const options = { style: "expanded", charset: false, sourceMap: false, logger: { warn() {}, debug() {} } };
const warmups = mode === "steady" ? 36 : 0;
const count = mode === "steady" ? 14 : 1;
const times = [];
const hashes = new Set();
let bytes;
for (let i = 0; i < warmups + count; i++) {
  const start = performance.now();
  const result = async ? await compiler.compileStringAsync(source, options) : compiler.compileString(source, options);
  const elapsed = performance.now() - start;
  if (i >= warmups) times.push(elapsed);
  bytes = Buffer.byteLength(result.css);
  hashes.add(createHash("sha256").update(result.css).digest("hex"));
}
if (compiler !== api) await compiler.dispose();
console.log(JSON.stringify({ times, bytes, hashes: [...hashes] }));
