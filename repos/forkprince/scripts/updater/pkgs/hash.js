const { isWayback, prefetch } = require("./wayback");
const { slug, normalize } = require("./text");

module.exports = async (url, unpack = false) => {
  const name = slug(url) || "download";

  if (isWayback(url)) return (await prefetch(url, { unpack, name })).hash;

  const args = ["store", "prefetch-file", normalize(url), "--json", "--name", name];

  if (unpack) args.push("--unpack");

  const proc = Bun.spawn(["nix", ...args], { stdout: "pipe", stderr: "pipe" });

  const [stdout, stderr, exitCode] = await Promise.all([
    new Response(proc.stdout).text(),
    new Response(proc.stderr).text(),
    proc.exited
  ]);

  if (exitCode !== 0) throw new Error(`Failed to prefetch file: ${stderr}`);

  return JSON.parse(stdout).hash;
}
