// Pi Roam's release install, made as apps/roam/scripts/release-local.ts makes one, with two differences for Nix:
// npm installs offline from the Nix-fetched cache, and pi-env's package carries no daemons here, since the
// derivation adds this machine's own build of the daemon afterwards. Run from the repository's root:
//   node release.ts <out>
// It leaves <out>/package.json, <out>/package-lock.json and <out>/node_modules, Pi Roam at
// <out>/node_modules/@earendil-works/pi-roam.

import { execFileSync } from "node:child_process";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";

const out = resolve(process.argv[2] ?? "");
const scripts = resolve("apps/roam/scripts");
const { buildRelease, REPOSITORY, ROAM } = await import(join(scripts, "build-release.ts"));
const { workspaceDependencies } = await import(join(scripts, "release-local.ts"));
const { releaseLock } = await import(join(scripts, "release-lock.ts"));

const npm = (args: string[], cwd: string): string =>
	execFileSync("npm", [...args, "--ignore-scripts"], { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "inherit"] });

const manifest = JSON.parse(await readFile(join(ROAM, "package.json"), "utf8"));
const workspace = await workspaceDependencies(manifest.dependencies);
for (const found of workspace) {
	const script = Object.hasOwn(found.scripts, "build:offline") ? "build:offline" : "build";
	execFileSync("npm", ["run", script], { cwd: found.directory, stdio: "inherit" });
}
await buildRelease();

const tarballs = join(out, "tarballs");
await mkdir(tarballs, { recursive: true });
const pack = (directory: string) => {
	const [packed] = JSON.parse(npm(["pack", "--json", "--pack-destination", tarballs], directory));
	return { name: packed.name as string, spec: `file:${join(tarballs, packed.filename)}`, integrity: packed.integrity };
};
const roam = pack(ROAM);
const dependencies = workspace.map(({ directory }: { directory: string }) => pack(directory));
const own = new Map([roam, ...dependencies].map(({ name, spec, integrity }) => [name, { spec, integrity }]));

const consumer = {
	private: true,
	type: "module",
	dependencies: { [roam.name]: roam.spec },
	overrides: Object.fromEntries(dependencies.map(({ name, spec }: { name: string; spec: string }) => [name, spec])),
};
await writeFile(join(out, "package.json"), `${JSON.stringify(consumer, null, "\t")}\n`);
const repositoryLock = JSON.parse(await readFile(join(REPOSITORY, "package-lock.json"), "utf8"));
const lock = releaseLock(repositoryLock, relative(REPOSITORY, ROAM), own);
await writeFile(join(out, "package-lock.json"), `${JSON.stringify(lock, null, "\t")}\n`);
npm(["ci", "--offline", "--omit=dev", "--no-audit", "--no-fund"], out);
