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

async function prefetchSubmodule(path: string, ref: string) {
  const { data } = await github.octokit.rest.repos.getContent({
    owner: repositoryOwner,
    repo: repositoryName,
    path,
    ref,
  });
  if (
    Array.isArray(data) ||
    data.type !== "submodule" ||
    typeof data.submodule_git_url !== "string"
  ) {
    throw new Error(`${repository}: ${path} at ${ref} is not a submodule`);
  }

  const submoduleRepository = parseGithubRepository(
    data.submodule_git_url,
    path,
  );
  const fetched = await github.prefetchArchive(submoduleRepository, data.sha);

  return {
    rev: data.sha,
    url: fetched.url,
    hash: fetched.hash,
  };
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
      Object.entries(submodulePaths).map(async ([name, path]) => [
        name,
        await prefetchSubmodule(path, rev),
      ]),
    );

    return {
      "pins.json": `${JSON.stringify(Object.fromEntries(entries), null, 2)}\n`,
    };
  },
);
