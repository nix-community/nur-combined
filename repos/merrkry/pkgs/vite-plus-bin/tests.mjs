import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";

const [prefix, version] = process.argv.slice(2);
const cwd = mkdtempSync(join(tmpdir(), "vite-plus-test-"));
const run = (command, args, input) =>
  execFileSync(join(prefix, "bin", command), args, { cwd, input, encoding: "utf8", timeout: 30_000 });
const vp = (args, input) => run("vp", args, input);

after(() => rmSync(cwd, { recursive: true, force: true }));

test("the global CLI loads its bundled toolchain and native tools offline", () => {
  const toolchain = JSON.parse(vp(["toolchain", "--global", "--json"]));
  assert.equal(toolchain.source.scope, "global");
  assert.equal(toolchain.source.vitePlusVersion, version);

  writeFileSync(
    join(cwd, "package.json"),
    JSON.stringify({
      private: true,
      scripts: { greeting: "node -p '40 + 2'", tracked: "node task.mjs" },
    }),
  );
  writeFileSync(join(cwd, "example.js"), "const answer=42;console.log(answer)\n");
  vp(["fmt", "example.js"]);
  assert.match(readFileSync(join(cwd, "example.js"), "utf8"), /const answer = 42;/);
  vp(["lint", "example.js"]);

  writeFileSync(join(cwd, "index.html"), '<script type="module" src="/example.js"></script>\n');
  vp(["build"]);
  assert.match(readFileSync(join(cwd, "dist/index.html"), "utf8"), /assets\/index-.*\.js/);

  writeFileSync(join(cwd, "example.test.js"), 'test("arithmetic", () => expect(2 + 2).toBe(4));\n');
  assert.match(vp(["test", "run", "--globals"]), /1 passed/);

  assert.equal(run("vpx", ["node", "-p", "40 + 2"]).trim(), "42");
  assert.match(run("vpr", ["greeting"]), /\b42\b/);
});

test("sync-versions uses the release's bundled toolchain manifest", () => {
  const contents = JSON.stringify({ dependencies: { "vite-plus": "1.0.0" } });
  const request = JSON.stringify({
    schemaVersion: 1,
    workspace: ".",
    manifests: [{ kind: "packageJson", path: "package.json", contents }],
  });
  const plan = JSON.parse(vp(["sync-versions", "--json"], request));
  assert.equal(JSON.parse(plan.replacements[0].after).dependencies["vite-plus"], version);
});

test("task caching restores outputs and tracks changes to inputs", () => {
  writeFileSync(join(cwd, "input.txt"), "first");
  writeFileSync(
    join(cwd, "task.mjs"),
    `import { readFileSync, writeFileSync } from "node:fs";
import { randomUUID } from "node:crypto";
writeFileSync("output.txt", readFileSync("input.txt", "utf8") + ":" + randomUUID());
`,
  );

  vp(["run", "--cache", "tracked"]);
  const first = readFileSync(join(cwd, "output.txt"), "utf8");
  assert.match(first, /^first:/);

  rmSync(join(cwd, "output.txt"));
  vp(["run", "--cache", "tracked"]);
  assert.equal(readFileSync(join(cwd, "output.txt"), "utf8"), first);

  writeFileSync(join(cwd, "input.txt"), "changed");
  vp(["run", "--cache", "tracked"]);
  assert.match(readFileSync(join(cwd, "output.txt"), "utf8"), /^changed:/);
});
