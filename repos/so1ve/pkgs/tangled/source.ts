import { tangled } from "nix-repin";

export default tangled.release({
  assets: {
    "aarch64-linux": "tangled-v{version}-aarch64-linux\\.tar\\.gz",
    "x86_64-linux": "tangled-v{version}-x86_64-linux\\.tar\\.gz",
  },
  repository: "tangled.org/core",
  stripPrefix: "cli-v",
  tagPattern: "cli-v[0-9]+\\.[0-9]+\\.[0-9]+",
});
