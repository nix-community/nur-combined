import { github } from "nix-repin";

export default github.tag({
  repository: "lxsmnsyc/narra",
  tagPattern: "v[0-9]+\\.[0-9]+\\.[0-9]+",
  stripPrefix: "v",
});
