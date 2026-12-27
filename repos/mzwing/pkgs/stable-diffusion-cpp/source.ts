import * as fs from "node:fs/promises";
import * as path from "node:path";
import { defineSource, github } from "nix-repin";

const repositoryOwner = "leejet";
const repositoryName = "stable-diffusion.cpp";
const repository = `${repositoryOwner}/${repositoryName}`;

const submodulePaths = {
  cutlass: "thirdparty/cutlass",
  frontend: "examples/server/frontend",
  ggml: "ggml",
} as const;

function parseGithubRepository(gitUrl: string, path: string): string {
  const match = gitUrl.match(
    /^https:\/\/github\.com\/([^/]+\/[^/]+?)(?:\.git)?$/,
  );
  if (!match) {
    throw new Error(
      `${repository}: unsupported submodule URL for ${path}: ${gitUrl}`,
    );
  }

  return match[1];
}

const shadercRepositories = {
  shaderc: "google/shaderc",
  glslang: "KhronosGroup/glslang",
  "spirv-tools": "KhronosGroup/SPIRV-Tools",
  "spirv-headers": "KhronosGroup/SPIRV-Headers",
} as const;

type ShadercSourceName = keyof typeof shadercRepositories;

interface ShadercArchive {
  url: string;
  sha256: string;
}

type ShadercSources = Record<ShadercSourceName, ShadercArchive>;

interface SubmodulePin {
  rev: string;
  url: string;
  hash: string;
}

async function prefetchSubmodule(
  submodulePath: string,
  ref: string,
): Promise<{ pin: SubmodulePin; storePath: string }> {
  const { data } = await github.octokit.rest.repos.getContent({
    owner: repositoryOwner,
    repo: repositoryName,
    path: submodulePath,
    ref,
  });
  if (
    Array.isArray(data) ||
    data.type !== "submodule" ||
    typeof data.submodule_git_url !== "string"
  ) {
    throw new Error(
      `${repository}: ${submodulePath} at ${ref} is not a submodule`,
    );
  }

  const submoduleRepository = parseGithubRepository(
    data.submodule_git_url,
    submodulePath,
  );
  const fetched = await github.prefetchArchive(submoduleRepository, data.sha);

  return {
    pin: {
      rev: data.sha,
      url: fetched.url,
      hash: fetched.hash,
    },
    storePath: fetched.storePath,
  };
}

function isHexString(value: string, expectedLength: number): boolean {
  if (value.length !== expectedLength) {
    return false;
  }
  for (let i = 0; i < value.length; i += 1) {
    const code = value.charCodeAt(i);
    const isDigit = code >= 48 && code <= 57;
    const isLowerHex = code >= 97 && code <= 102;
    if (!isDigit && !isLowerHex) {
      return false;
    }
  }
  return true;
}

function isExpectedArchiveUrl(
  url: unknown,
  expectedRepository: string,
): url is string {
  const prefix = `https://codeload.github.com/${expectedRepository}/tar.gz/`;
  return (
    typeof url === "string" &&
    url.startsWith(prefix) &&
    isHexString(url.slice(prefix.length), 40)
  );
}

async function readShadercSources(
  ggmlStorePath: string,
): Promise<ShadercSources> {
  const manifestPath = path.join(
    ggmlStorePath,
    "src/ggml-vulkan/cmake/shaderc/sources.json",
  );
  const raw: unknown = JSON.parse(await fs.readFile(manifestPath, "utf8"));
  if (raw === null || typeof raw !== "object" || Array.isArray(raw)) {
    throw new Error(`${repository}: invalid shaderc sources manifest`);
  }

  const manifest = raw as Record<string, unknown>;
  const result = {} as ShadercSources;
  for (const name of Object.keys(shadercRepositories) as ShadercSourceName[]) {
    const entry = manifest[name];
    if (entry === null || typeof entry !== "object" || Array.isArray(entry)) {
      throw new Error(
        `${repository}: missing shaderc source entry "${name}" in ${manifestPath}`,
      );
    }
    const { url, sha256 } = entry as Record<string, unknown>;
    if (
      !isExpectedArchiveUrl(url, shadercRepositories[name]) ||
      typeof sha256 !== "string" ||
      !isHexString(sha256, 64)
    ) {
      throw new Error(
        `${repository}: invalid url or sha256 for shaderc source "${name}" in ${manifestPath}`,
      );
    }
    result[name] = { url, sha256 };
  }

  return result;
}

export default defineSource(
  github.release({
    repository,
    tagPattern: "master-[0-9]+-[0-9a-f]+",
    stripPrefix: "master-",
  }),
  async (source) => {
    const sourceNix = source.files()["source.nix"];
    if (typeof sourceNix !== "string") {
      throw new Error(`${repository}: missing generated source.nix`);
    }
    const revLiteral = sourceNix.match(/\n  rev = ("[^"]+");/)?.[1];
    if (!revLiteral) {
      throw new Error(
        `${repository}: could not find rev in generated source.nix`,
      );
    }
    const rev = JSON.parse(revLiteral) as string;

    const entries = await Promise.all(
      Object.entries(submodulePaths).map(
        async ([name, submodulePath]) =>
          [name, await prefetchSubmodule(submodulePath, rev)] as const,
      ),
    );
    const submodules = Object.fromEntries(entries) as Record<
      keyof typeof submodulePaths,
      { pin: SubmodulePin; storePath: string }
    >;
    const shaderc = await readShadercSources(submodules.ggml.storePath);

    return {
      "pins.json": `${JSON.stringify(
        {
          cutlass: submodules.cutlass.pin,
          frontend: submodules.frontend.pin,
          ggml: submodules.ggml.pin,
          shaderc,
        },
        null,
        2,
      )}\n`,
    };
  },
);
