import { github } from "nix-repin";

export default github.release({
  repository: "Guang233/CirrusMusic",
  stripPrefix: "v",
});
