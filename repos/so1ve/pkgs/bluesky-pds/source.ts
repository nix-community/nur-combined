import { defineSource, github, pnpm } from "nix-repin";

export default defineSource(
  github.tag({
    repository: "bluesky-social/pds",
    stripPrefix: "v",
    tagPattern: "v[0-9]+\\.[0-9]+\\.[0-9]+",
  }),
  pnpm.lock(),
);
