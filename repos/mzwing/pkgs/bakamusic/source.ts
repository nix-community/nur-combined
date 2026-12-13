import { codeberg, defineSource, github } from "nix-repin";
import { crate2nix } from "../../internal/sources.ts";

export default defineSource(
  github.release({
    repository: "Zencok/BakaMusic",
    tagPattern: "v[0-9]+\\.[0-9]+\\.[0-9]+",
    stripPrefix: "v",
  }),
  async (source) => {
    const lock = JSON.parse(await source.readSourceFile("package-lock.json"));
    const koffiVersion: string = lock.packages["node_modules/koffi"].version;
    // rygel tags each koffi release as koffi/<version>
    const koffiTag = `koffi/${koffiVersion}`;
    const [{ rev: koffiCommit }, { version: taggedVersion }] =
      await Promise.all([
        codeberg.resolveRef("Koromix/rygel", koffiTag),
        codeberg
          .readFile("Koromix/rygel", koffiTag, "src/koffi/package.json")
          .then(JSON.parse),
      ]);
    if (taggedVersion !== koffiVersion) {
      throw new Error(
        `bakamusic: rygel tag ${koffiTag} carries koffi ${taggedVersion}`,
      );
    }

    const koffi = await codeberg.prefetchArchive("Koromix/rygel", koffiCommit, {
      unpack: false,
    });
    const pins = {
      koffi: { commit: koffiCommit, hash: koffi.hash, version: koffiVersion },
    };

    return { "pins.json": `${JSON.stringify(pins, null, 2)}\n` };
  },
  crate2nix({ manifest: "src/rust/Cargo.toml" }),
);
