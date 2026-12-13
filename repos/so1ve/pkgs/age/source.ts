import { defineSource, github, go } from "nix-repin";

export default defineSource(
  github.release({
    repository: "FiloSottile/age",
    stripPrefix: "v",
  }),
  go.lock(),
);
