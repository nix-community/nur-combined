import { defineSource, github } from "nix-repin";
import { crate2nix } from "../../internal/sources.ts";

export default defineSource(
  github.branch({
    repository: "mzwing/cnb-cli",
    branch: "main",
  }),
  crate2nix(),
);
