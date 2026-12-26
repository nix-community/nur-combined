import { github } from "nix-repin";

export default github.release({
  assets: {
    "x86_64-linux": "MaaEnd-linux-x86_64-v{version}.tar.gz",
  },
  repository: "MaaEnd/MaaEnd",
  stripPrefix: "v",
});
