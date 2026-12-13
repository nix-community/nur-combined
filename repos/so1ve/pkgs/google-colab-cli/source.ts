import { github } from "nix-repin";

export default github.tag({
  repository: "googlecolab/google-colab-cli",
  stripPrefix: "v",
  tagPattern: "v[0-9]+\\.[0-9]+\\.[0-9]+",
});
