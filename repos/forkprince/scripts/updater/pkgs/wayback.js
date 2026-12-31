const fs = require("fs/promises");
const path = require("path");
const os = require("os");

const USER_AGENT = "Mozilla/5.0 (compatible; nur-packages)";

function isWayback(url) {
  return /(?:^|\/\/)(?:[^/]+\.)?web\.archive\.org\/web\//i.test(url);
}

function slug(text) {
  return text.replace(/[^a-zA-Z0-9+._-]/g, "-").replace(/^-+|-+$/g, "");
}

async function run(command, failure) {
  const child = Bun.spawn(command, { stdout: "pipe", stderr: "pipe" });

  const [output, error, code] = await Promise.all([
    new Response(child.stdout).text(),
    new Response(child.stderr).text(),
    child.exited
  ]);

  if (code !== 0) throw new Error(`${failure}: ${error}`);

  return output;
}

async function prefetch(url, { unpack = false, name = "download" } = {}) {
  const folder = await fs.mkdtemp(path.join(os.tmpdir(), "nur-wayback-"));
  const file = path.join(folder, slug(name) || "download");

  try {
    await run(["curl", "-fsSL", "--retry", "3", "-A", USER_AGENT, "-o", file, url], `Failed to download ${url}`);

    const command = ["nix", "store", "prefetch-file", encodeURI(`file://${file}`), "--json", "--name", name];
    if (unpack) command.push("--unpack");

    return JSON.parse(await run(command, "Failed to prefetch file"));
  } finally {
    await fs.rm(folder, { recursive: true, force: true });
  }
}

module.exports = {
  USER_AGENT,
  isWayback,
  prefetch
};
