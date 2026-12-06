import { Buffer } from "node:buffer";
import { defineSource, github } from "nix-repin";

interface PypiRelease {
  info: { version: string; requires_dist: string[] | null };
  urls: { digests: { sha256: string }; packagetype: string; url: string }[];
}

async function fetchWheel(name: string, version?: string) {
  const endpoint = version
    ? `https://pypi.org/pypi/${name}/${version}/json`
    : `https://pypi.org/pypi/${name}/json`;
  const response = await fetch(endpoint);
  if (!response.ok) {
    throw new Error(`${endpoint}: HTTP ${response.status}`);
  }
  const release = (await response.json()) as PypiRelease;
  const wheel = release.urls.find(
    (entry) =>
      entry.packagetype === "bdist_wheel" &&
      entry.url.endsWith("-py3-none-any.whl"),
  );
  if (!wheel) {
    throw new Error(
      `${name} ${release.info.version}: no pure-Python wheel found`,
    );
  }
  const hash = `sha256-${Buffer.from(wheel.digests.sha256, "hex").toString("base64")}`;
  return {
    pin: {
      version: release.info.version,
      url: wheel.url,
      hash,
    },
    requiresDist: release.info.requires_dist ?? [],
  };
}

export default defineSource(
  github.tag({
    repository: "googlecolab/google-colab-cli",
    tagPattern: "v[0-9]+\\.[0-9]+\\.[0-9]+",
    stripPrefix: "v",
  }),
  async (source) => {
    const pyproject = await source.readSourceFile("pyproject.toml");
    const kernelClientMatch = pyproject.match(
      /"jupyter-kernel-client==([^"]+)"/,
    );
    if (!kernelClientMatch) {
      throw new Error(
        "google-colab-cli: jupyter-kernel-client pin changed in pyproject.toml; review packaging",
      );
    }
    const kernelClient = await fetchWheel(
      "jupyter-kernel-client",
      kernelClientMatch[1],
    );
    const mimetypesVersion = kernelClient.requiresDist
      .find((specifier) => /^jupyter[-_]mimetypes(?:\b|$)/.test(specifier))
      ?.match(/==\s*([^\s;]+)/)?.[1];
    const mimetypes = await fetchWheel("jupyter-mimetypes", mimetypesVersion);
    return {
      "pins.json": `${JSON.stringify(
        {
          jupyterKernelClient: kernelClient.pin,
          jupyterMimetypes: mimetypes.pin,
        },
        null,
        2,
      )}\n`,
    };
  },
);
