import * as path from "node:path";

import { defineSource, github, nix, runCommand, semver } from "nix-repin";

import { gomod2nix } from "./sources.ts";

export type HiddifyChannel = "stable" | "beta" | "alpha";

const hiddifyOwner = "hiddify";
const hiddifyAppRepo = "hiddify-app";
const hiddifyCoreRepo = "hiddify-core";
const hiddifySingBoxRepo = "hiddify-sing-box";
const hiddifySingBoxGitUrl = `https://github.com/${hiddifyOwner}/${hiddifySingBoxRepo}.git`;
const upstreamOwner = "SagerNet";
const upstreamSingBoxRepo = "sing-box";

const stableTagPattern = /^v(\d+(?:\.\d+)+)$/;
const betaTagPattern = /^v(\d+(?:\.\d+)+(?:[.-](?:beta|rc)(?:\.?\d+)*)?)$/;
const alphaAppTagPattern = /^v(\d+(?:\.\d+)+[.-](?:dev|alpha)(?:\.?\d+)*)$/;
const alphaCoreTagPattern =
  /^v(\d+(?:\.\d+)+(?:[.-](?:alpha|beta|rc|dev)(?:\.?\d+)*)?)$/;

const fallbackOrderByChannel: Record<
  HiddifyChannel,
  readonly HiddifyChannel[]
> = {
  stable: ["stable"],
  beta: ["beta", "stable"],
  alpha: ["alpha", "beta", "stable"],
};

const preReleaseRank: Record<string, number> = {
  dev: 0,
  alpha: 1,
  beta: 2,
  rc: 3,
};
const numericSuffixPattern = /^\d+$/;

interface ChannelCandidate {
  sourceRepo: typeof hiddifyAppRepo | typeof hiddifyCoreRepo;
  tag: string;
  version: string;
}

function parseVersion(version: string): {
  numbers: number[];
  suffix: string;
} {
  const match = version.match(/^(\d+(?:\.\d+)*)(.*)$/);
  if (!match) {
    throw new Error(`Invalid Hiddify version: ${version}`);
  }

  return {
    numbers: match[1].split(".").map((segment) => Number(segment)),
    suffix: match[2],
  };
}

function compareSuffixTokens(left: string, right: string): number {
  if (numericSuffixPattern.test(left) && numericSuffixPattern.test(right)) {
    return Number(left) - Number(right);
  }

  const leftRank = preReleaseRank[left];
  const rightRank = preReleaseRank[right];
  if (leftRank !== undefined && rightRank !== undefined) {
    return leftRank - rightRank;
  }

  return left < right ? -1 : left > right ? 1 : 0;
}

function compareVersions(left: string, right: string): number {
  const parsedLeft = parseVersion(left);
  const parsedRight = parseVersion(right);
  const maxNumbers = Math.max(
    parsedLeft.numbers.length,
    parsedRight.numbers.length,
  );

  for (let index = 0; index < maxNumbers; index += 1) {
    const leftValue = parsedLeft.numbers[index] ?? 0;
    const rightValue = parsedRight.numbers[index] ?? 0;
    if (leftValue !== rightValue) {
      return leftValue - rightValue;
    }
  }

  if (parsedLeft.suffix === parsedRight.suffix) {
    return 0;
  }
  if (parsedLeft.suffix === "") {
    return 1;
  }
  if (parsedRight.suffix === "") {
    return -1;
  }

  const leftTokens = parsedLeft.suffix.replace(/^[.-]/, "").split(/[.-]/);
  const rightTokens = parsedRight.suffix.replace(/^[.-]/, "").split(/[.-]/);
  const maxTokens = Math.max(leftTokens.length, rightTokens.length);

  for (let index = 0; index < maxTokens; index += 1) {
    const leftToken = leftTokens[index];
    const rightToken = rightTokens[index];
    if (leftToken === undefined) {
      return -1;
    }
    if (rightToken === undefined) {
      return 1;
    }
    const difference = compareSuffixTokens(leftToken, rightToken);
    if (difference !== 0) {
      return difference;
    }
  }

  return 0;
}

function pickNewestCandidate(
  candidates: ChannelCandidate[],
): ChannelCandidate | undefined {
  let newest: ChannelCandidate | undefined;
  for (const candidate of candidates) {
    if (!newest || compareVersions(candidate.version, newest.version) > 0) {
      newest = candidate;
    }
  }

  return newest;
}

async function fetchSubmoduleSha(
  repo: string,
  submodulePath: string,
  ref: string,
): Promise<string> {
  const { data } = await github.octokit.rest.repos.getContent({
    owner: hiddifyOwner,
    repo,
    path: submodulePath,
    ref,
  });
  if (Array.isArray(data) || data.type !== "submodule" || !data.sha) {
    throw new Error(
      `${hiddifyOwner}/${repo}: ${submodulePath} at ${ref} is not a submodule`,
    );
  }

  return data.sha;
}

async function resolveAppCoreVersion(appTag: string): Promise<string> {
  const { data } = await github.octokit.rest.repos.getContent({
    owner: hiddifyOwner,
    repo: hiddifyAppRepo,
    path: "dependencies.properties",
    ref: appTag,
  });
  if (Array.isArray(data) || data.type !== "file" || !("content" in data)) {
    throw new Error(
      `${hiddifyOwner}/${hiddifyAppRepo}: dependencies.properties missing at ${appTag}`,
    );
  }

  const content = Buffer.from(data.content, "base64").toString("utf8");
  const match = content.match(/^core\.version\s*=\s*(.+)$/m);
  if (!match) {
    throw new Error(
      `${hiddifyOwner}/${hiddifyAppRepo}: core.version missing at ${appTag}`,
    );
  }

  return `v${match[1].trim()}`;
}

async function resolveSingBoxRev(candidate: ChannelCandidate): Promise<string> {
  if (candidate.sourceRepo === hiddifyCoreRepo) {
    return fetchSubmoduleSha(
      hiddifyCoreRepo,
      hiddifySingBoxRepo,
      candidate.tag,
    );
  }

  let coreRef: string;
  try {
    coreRef = await fetchSubmoduleSha(
      hiddifyAppRepo,
      hiddifyCoreRepo,
      candidate.tag,
    );
  } catch {
    coreRef = await resolveAppCoreVersion(candidate.tag);
  }

  return fetchSubmoduleSha(hiddifyCoreRepo, hiddifySingBoxRepo, coreRef);
}

async function selectChannelCandidate(
  channel: HiddifyChannel,
): Promise<ChannelCandidate> {
  const releases = await github.octokit.paginate(
    github.octokit.rest.repos.listReleases,
    {
      owner: hiddifyOwner,
      repo: hiddifyAppRepo,
      per_page: 100,
    },
  );

  const stableCandidates: ChannelCandidate[] = [];
  const betaCandidates: ChannelCandidate[] = [];
  const alphaCandidates: ChannelCandidate[] = [];

  for (const release of releases) {
    if (release.draft) {
      continue;
    }
    if (!release.prerelease) {
      const stableMatch = release.tag_name.match(stableTagPattern);
      if (stableMatch) {
        stableCandidates.push({
          sourceRepo: hiddifyAppRepo,
          tag: release.tag_name,
          version: stableMatch[1],
        });
      }
      continue;
    }

    const betaMatch = release.tag_name.match(betaTagPattern);
    if (betaMatch) {
      betaCandidates.push({
        sourceRepo: hiddifyAppRepo,
        tag: release.tag_name,
        version: betaMatch[1],
      });
      continue;
    }

    const alphaAppMatch = release.tag_name.match(alphaAppTagPattern);
    if (alphaAppMatch) {
      alphaCandidates.push({
        sourceRepo: hiddifyAppRepo,
        tag: release.tag_name,
        version: alphaAppMatch[1],
      });
    }
  }

  if (channel === "alpha") {
    const coreTags = await github.octokit.paginate(
      github.octokit.rest.repos.listTags,
      {
        owner: hiddifyOwner,
        repo: hiddifyCoreRepo,
        per_page: 100,
      },
    );
    for (const tag of coreTags) {
      const coreMatch = tag.name.match(alphaCoreTagPattern);
      if (coreMatch) {
        alphaCandidates.push({
          sourceRepo: hiddifyCoreRepo,
          tag: tag.name,
          version: coreMatch[1],
        });
      }
    }
  }

  const bestByChannel: Partial<Record<HiddifyChannel, ChannelCandidate>> = {
    stable: pickNewestCandidate(stableCandidates),
    beta: pickNewestCandidate(betaCandidates),
    alpha: pickNewestCandidate(alphaCandidates),
  };

  const availableFallbacks = fallbackOrderByChannel[channel]
    .map((candidateChannel) => bestByChannel[candidateChannel])
    .filter(
      (candidate): candidate is ChannelCandidate => candidate !== undefined,
    );

  const selected = pickNewestCandidate(availableFallbacks);
  if (!selected) {
    throw new Error(`Failed to find Hiddify release for channel ${channel}`);
  }

  return selected;
}

async function prefetchWithSubmodules(
  rev: string,
): Promise<{ hash: string; storePath: string }> {
  const output = await runCommand("nix-prefetch-git", [
    "--quiet",
    "--fetch-submodules",
    "--url",
    hiddifySingBoxGitUrl,
    "--rev",
    rev,
  ]);
  const parsed = JSON.parse(output) as { hash: string; path: string };

  return { hash: parsed.hash, storePath: parsed.path };
}

interface UpstreamTag {
  tag: string;
  version: string;
}

let upstreamTagsPromise: Promise<UpstreamTag[]> | undefined;
const upstreamVersionByRev = new Map<string, Promise<string>>();

function parseStrictSemver(rawVersion: string): string | undefined {
  const parsed = semver.parse(rawVersion);
  if (!parsed) {
    return undefined;
  }
  const canonical =
    parsed.build.length > 0
      ? `${parsed.version}+${parsed.build.join(".")}`
      : parsed.version;
  return canonical === rawVersion ? parsed.version : undefined;
}

function parseUpstreamTagVersion(tagName: string): string | undefined {
  return tagName.startsWith("v")
    ? parseStrictSemver(tagName.slice(1))
    : undefined;
}

function fetchUpstreamTags(): Promise<UpstreamTag[]> {
  if (!upstreamTagsPromise) {
    upstreamTagsPromise = github.octokit
      .paginate(github.octokit.rest.repos.listTags, {
        owner: upstreamOwner,
        repo: upstreamSingBoxRepo,
        per_page: 100,
      })
      .then((tags) =>
        tags
          .map((tag) => {
            const version = parseUpstreamTagVersion(tag.name);
            return version ? { tag: tag.name, version } : undefined;
          })
          .filter((entry): entry is UpstreamTag => entry !== undefined)
          .sort((left, right) => semver.rcompare(left.version, right.version)),
      );
  }
  return upstreamTagsPromise;
}

function resolveUpstreamSingBoxVersion(rev: string): Promise<string> {
  let pending = upstreamVersionByRev.get(rev);
  if (!pending) {
    pending = (async () => {
      const upstreamTags = await fetchUpstreamTags();
      // Walk tags in SemVer order because alpha and beta branches diverge in ancestry
      for (const candidate of upstreamTags) {
        const { data } =
          await github.octokit.rest.repos.compareCommitsWithBasehead({
            owner: upstreamOwner,
            repo: upstreamSingBoxRepo,
            basehead: `${candidate.tag}...${hiddifyOwner}:${rev}`,
            per_page: 1,
          });
        if (data.status === "ahead" || data.status === "identical") {
          return candidate.version;
        }
      }
      throw new Error(
        `Failed to find upstream ${upstreamOwner}/${upstreamSingBoxRepo} ancestor tag for ${rev}`,
      );
    })();
    upstreamVersionByRev.set(rev, pending);
  }
  return pending;
}

export const hiddifySingBox = (channel: HiddifyChannel) =>
  defineSource(async (source) => {
    const candidate = await selectChannelCandidate(channel);
    const rev = await resolveSingBoxRev(candidate);
    const hiddifySuffix = `-hiddify-${candidate.version}`;
    if (
      await source.shouldSkip(async () => {
        const existing = await nix.evalSource(
          path.join(source.packageDirectory, "source.nix"),
          ["version", "rev"],
        );
        if (
          !existing ||
          existing.rev !== rev ||
          typeof existing.version !== "string" ||
          !existing.version.endsWith(hiddifySuffix)
        ) {
          return false;
        }
        const baseVersion = existing.version.slice(0, -hiddifySuffix.length);
        return parseStrictSemver(baseVersion) === baseVersion;
      })
    ) {
      return false;
    }

    const upstreamVersion = await resolveUpstreamSingBoxVersion(rev);
    const version = `${upstreamVersion}${hiddifySuffix}`;

    const fetched = await prefetchWithSubmodules(rev);
    source.setNixSource(fetched.storePath, { version, rev }, (attributes) =>
      nix.renderSource(
        ["fetchFromGitHub"],
        attributes,
        `  src = fetchFromGitHub {
    owner = ${nix.string(hiddifyOwner)};
    repo = ${nix.string(hiddifySingBoxRepo)};
    inherit rev;
    hash = ${nix.string(fetched.hash)};
    fetchSubmodules = true;
  };`,
      ),
    );
  }, gomod2nix());
