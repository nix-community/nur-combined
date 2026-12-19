{
  lib,
  stdenv,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs,
  node-gyp,
  python3,
  pkg-config,
  vips,
  git,
  makeWrapper,
  autoPatchelfHook,
}:

buildNpmPackage (finalAttrs: {
  pname = "quartz";
  version = "5.5.0";

  src = fetchFromGitHub {
    owner = "jackyzha0";
    repo = "quartz";
    tag = "v${finalAttrs.version}";
    hash = "sha256-LVMfNC1w8eNca90nHdqAl8hROam492uagFAs78IlMN0=";
  };

  inherit nodejs;
  npmDepsHash = "sha256-uDULbPX76Ig9p0z7D9BQ0ihWNKVXdWyC0+d49gWdNF8=";
  npmRebuildFlags = [ "--ignore-scripts" ];
  dontNpmBuild = true;

  nativeBuildInputs = [
    node-gyp
    python3
    pkg-config
    makeWrapper
    autoPatchelfHook
  ];

  buildInputs = [
    vips
    stdenv.cc.cc.lib
  ];

  disallowedReferences = [
    finalAttrs.npmDeps
    node-gyp
    python3
  ];

  # Allow running `quartz` globally from any Markdown/Obsidian directory by
  # resolving Quartz's own static files, build entrypoints, and host node_modules
  # from QUARTZ_HOME while keeping user configs, plugins, cache, and output in cwd.
  postPatch = ''
    substituteInPlace quartz/cli/constants.js \
      --replace-fail \
        'import path from "path"' \
        'import os from "os"
import path from "path"' \
      --replace-fail \
        'export const cacheDir = path.join(cwd, ".quartz-cache")
export const cacheFile = "./quartz/.quartz-cache/transpiled-build.mjs"' \
        'export const quartzHome = process.env.QUARTZ_HOME || cwd
export const cacheDir = path.join(process.env.XDG_CACHE_HOME || path.join(os.homedir(), ".cache"), "quartz")
export const cacheFile = path.join(cacheDir, "transpiled-build.mjs")' \
      --replace-fail \
        'export const fp = "./quartz/build.ts"' \
        'export const fp = path.join(quartzHome, "quartz", "build.ts")' \
      --replace-fail \
        'export const { version } = JSON.parse(readFileSync("./package.json").toString())' \
        'export const { version } = JSON.parse(readFileSync(path.join(quartzHome, "package.json")).toString())'

    substituteInPlace quartz/cli/handlers.js \
      --replace-fail \
        '  cacheFile,
  cwd,
} from "./constants.js"' \
        '  cacheFile,
  cwd,
  quartzHome,
} from "./constants.js"' \
      --replace-fail \
        '    entryPoints: [fp],
    outfile: cacheFile,' \
        '    entryPoints: [fp],
    outfile: cacheFile,
    nodePaths: [path.join(quartzHome, "node_modules")],' \
      --replace-fail \
        '            const sourcefile = path.relative(path.resolve("."), args.path)
            const resolveDir = path.dirname(sourcefile)' \
        '            const sourcefile = path.basename(args.path)
            const resolveDir = path.dirname(args.path)' \
      --replace-fail \
        '              platform: "browser",
              format: "esm",
            })' \
        '              platform: "browser",
              format: "esm",
              nodePaths: [path.join(quartzHome, "node_modules")],
            })' \
      --replace-fail \
        'const outputFileName = "quartz/.quartz-cache/transpiled-build.mjs"
      const meta = result.metafile.outputs[outputFileName]' \
        'const outputFileName = Object.keys(result.metafile.outputs)[0]
      const meta = result.metafile.outputs[outputFileName]' \
      --replace-fail \
        'const { default: buildQuartz } = await import(`../../''${cacheFile}?update=''${randomUUID()}`)' \
        'const { default: buildQuartz } = await import(`''${pathToFileURL(cacheFile).href}?update=''${randomUUID()}`)'

    substituteInPlace quartz/util/path.ts \
      --replace-fail \
        'export const QUARTZ = "quartz"' \
        'export const QUARTZ = /* @__PURE__ */ (() => typeof process !== "undefined" && process.env?.QUARTZ_HOME ? `''${process.env.QUARTZ_HOME}/quartz` : "quartz")()'

    substituteInPlace quartz/processors/parse.ts \
      --replace-fail \
        'import path from "path"' \
        'import os from "os"
import path from "path"' \
      --replace-fail \
        '  const cacheFile = "./.quartz-cache/transpiled-worker.mjs"
  const fp = "./quartz/worker.ts"
  return esbuild.build({
    entryPoints: [fp],
    outfile: path.join(QUARTZ, cacheFile),' \
        '  const cacheDir = path.join(process.env.XDG_CACHE_HOME || path.join(os.homedir(), ".cache"), "quartz")
  const cacheFile = path.join(cacheDir, "transpiled-worker.mjs")
  const fp = process.env.QUARTZ_HOME
    ? path.join(process.env.QUARTZ_HOME, "quartz", "worker.ts")
    : "./quartz/worker.ts"
  return esbuild.build({
    entryPoints: [fp],
    outfile: cacheFile,
    nodePaths: process.env.QUARTZ_HOME ? [path.join(process.env.QUARTZ_HOME, "node_modules")] : undefined,' \
      --replace-fail \
        'const pool = workerpool.pool("./quartz/bootstrap-worker.mjs", {' \
        'const pool = workerpool.pool(
      process.env.QUARTZ_HOME
        ? path.join(process.env.QUARTZ_HOME, "quartz", "bootstrap-worker.mjs")
        : "./quartz/bootstrap-worker.mjs",
      {'

    substituteInPlace quartz/bootstrap-worker.mjs \
      --replace-fail \
        'import workerpool from "workerpool"
const cacheFile = "./.quartz-cache/transpiled-worker.mjs"
const { parseMarkdown, processHtml } = await import(cacheFile)' \
        'import os from "node:os"
import path from "node:path"
import { pathToFileURL } from "node:url"
import workerpool from "workerpool"
const cacheDir = path.join(process.env.XDG_CACHE_HOME || path.join(os.homedir(), ".cache"), "quartz")
const cacheFile = pathToFileURL(path.join(cacheDir, "transpiled-worker.mjs")).href
const { parseMarkdown, processHtml } = await import(cacheFile)'

    substituteInPlace quartz/plugins/loader/config-extends.ts \
      --replace-fail \
        'const quartzRoot = options.quartzRoot ?? process.cwd()' \
        'const quartzRoot = options.quartzRoot ?? process.env.QUARTZ_HOME ?? process.cwd()'

    substituteInPlace quartz/plugins/loader/config-loader.ts \
      --replace-fail \
        'const DEFAULT_CONFIG_YAML_PATH = path.join(process.cwd(), "quartz.config.default.yaml")' \
        'const DEFAULT_CONFIG_YAML_PATH = path.join(process.env.QUARTZ_HOME || process.cwd(), "quartz.config.default.yaml")'

    substituteInPlace quartz/cli/plugin-data.js \
      --replace-fail \
        'const DEFAULT_CONFIG_YAML_PATH = path.join(process.cwd(), "quartz.config.default.yaml")' \
        'const DEFAULT_CONFIG_YAML_PATH = path.join(process.env.QUARTZ_HOME || process.cwd(), "quartz.config.default.yaml")' \
      --replace-fail \
        'const TEMPLATES_DIR = path.join(process.cwd(), "quartz", "cli", "templates")' \
        'const TEMPLATES_DIR = path.join(process.env.QUARTZ_HOME || process.cwd(), "quartz", "cli", "templates")' \
      --replace-fail \
        'return path.join(process.cwd(), "node_modules", ...pkgName.split("/"))' \
        'return path.join(process.env.QUARTZ_HOME || process.cwd(), "node_modules", ...pkgName.split("/"))'

    substituteInPlace quartz/cli/npm-plugins.js \
      --replace-fail \
        'export function isHostDependency(name, root = process.cwd()) {' \
        'export function isHostDependency(name, root = process.env.QUARTZ_HOME || process.cwd()) {' \
      --replace-fail \
        'export function isPinnedNpmPluginInstalled(name, pluginsDir, root = process.cwd()) {' \
        'export function isPinnedNpmPluginInstalled(name, pluginsDir, root = process.env.QUARTZ_HOME || process.cwd()) {' \
      --replace-fail \
        'const hostRoot = path.dirname(quartzDir)' \
        'const hostRoot = process.env.QUARTZ_HOME || path.dirname(quartzDir)'

    substituteInPlace quartz/cli/compat.js \
      --replace-fail \
        'export function readQuartzVersion(root = process.cwd()) {' \
        'export function readQuartzVersion(root = process.env.QUARTZ_HOME || process.cwd()) {'

    substituteInPlace quartz/cli/info.js \
      --replace-fail \
        'export async function collectInfo(root = process.cwd()) {' \
        'export async function collectInfo(root = process.env.QUARTZ_HOME || process.cwd()) {'

    substituteInPlace quartz/cli/plugin-git-handlers.js \
      --replace-fail \
        'const hostNodeModules = path.join(quartzRoot, "node_modules")' \
        'const hostNodeModules = path.join(process.env.QUARTZ_HOME || quartzRoot, "node_modules")'

    substituteInPlace quartz/plugins/loader/gitLoader.ts \
      --replace-fail \
        'const hostNodeModules = path.join(quartzRoot, "node_modules")' \
        'const hostNodeModules = path.join(process.env.QUARTZ_HOME || quartzRoot, "node_modules")' \
      --replace-fail \
        'const quartzPkgPath = path.join(process.cwd(), "package.json")' \
        'const quartzPkgPath = path.join(process.env.QUARTZ_HOME || process.cwd(), "package.json")'
  '';

  buildPhase = ''
    runHook preBuild
    # Rebuild sharp against nixpkgs libvips; patchelf corrupts upstream's
    # monolithic prebuilt @img/sharp-libvips-linux-x64/lib/libvips-cpp.so.
    rm -rf node_modules/@img/sharp-linux* node_modules/@img/sharp-libvips-*
    (
      cd node_modules/sharp
      NODE_PATH="$PWD/..:${node-gyp}/lib/node_modules" \
        SHARP_FORCE_GLOBAL_LIBVIPS=1 \
        npm_config_nodedir="${nodejs}" \
        node install/build.js
    )
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/quartz" "$out/bin"
    cp -r \
      package.json \
      quartz \
      quartz.config.default.yaml \
      quartz.ts \
      tsconfig.json \
      globals.d.ts \
      index.d.ts \
      node_modules \
      "$out/lib/quartz/"

    install -Dm644 ${./esm-resolve-hook.mjs} "$out/lib/quartz/esm-resolve-hook.mjs"
    # Remove unused musl optional native prebuilds on glibc Linux.
    rm -rf "$out/lib/quartz/node_modules"/*musl* "$out/lib/quartz/node_modules"/@*/*musl*
    # Keep only the compiled sharp .node addon; node-gyp's config.gypi and
    # Makefiles embed build-only paths (npmDeps, node-gyp, python3, -dev libs).
    find "$out/lib/quartz/node_modules/sharp/src/build" -mindepth 1 -maxdepth 1 ! -name Release -exec rm -rf {} +
    find "$out/lib/quartz/node_modules/sharp/src/build/Release" -mindepth 1 -maxdepth 1 ! -name '*.node' -exec rm -rf {} +

    # Patch bundled @quartz-community plugins that hardcode relative "quartz" paths
    # so static assets resolve from QUARTZ_HOME and font cache stays writable.
    substituteInPlace \
      "$out/lib/quartz/node_modules/@quartz-community/favicon/dist/index.js" \
      "$out/lib/quartz/node_modules/@quartz-community/og-image/dist/index.js" \
      --replace-fail \
        'var QUARTZ = "quartz";' \
        'var QUARTZ = process.env.QUARTZ_HOME ? process.env.QUARTZ_HOME + "/quartz" : "quartz";'
    substituteInPlace \
      "$out/lib/quartz/node_modules/@quartz-community/og-image/dist/index.js" \
      --replace-fail \
        'const mapPath = path2.join("quartz", "util", "emojimap.json");' \
        'const mapPath = path2.join(process.env.QUARTZ_HOME ? process.env.QUARTZ_HOME + "/quartz" : "quartz", "util", "emojimap.json");' \
      --replace-fail \
        'const cacheDir = path.join(QUARTZ, ".quartz-cache", "fonts");' \
        'const cacheDir = path.join(process.env.XDG_CACHE_HOME || path.join(process.env.HOME || "/tmp", ".cache"), "quartz", "fonts");'

    patchShebangs --build "$out/lib/quartz"

    makeWrapper "${nodejs}/bin/node" "$out/bin/quartz" \
      --add-flags "--no-deprecation" \
      --add-flags "$out/lib/quartz/quartz/bootstrap-cli.mjs" \
      --set QUARTZ_HOME "$out/lib/quartz" \
      --set NODE_PATH "$out/lib/quartz/node_modules" \
      --set NODE_OPTIONS "--import=$out/lib/quartz/esm-resolve-hook.mjs" \
      --prefix PATH : "${
        lib.makeBinPath [
          nodejs
          git
        ]
      }"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    tmp="$(mktemp -d)"
    (cd "$tmp" && test "$("$out/bin/quartz" --version)" = "${finalAttrs.version}")
    QUARTZ_HOME="$out/lib/quartz" \
      "${nodejs}/bin/node" --import="$out/lib/quartz/esm-resolve-hook.mjs" \
      -e 'import("sharp").then((s) => { if (!s.default.versions.vips) process.exit(1); })'
    rm -rf "$tmp"
    runHook postInstallCheck
  '';

  meta = {
    description = "Fast, batteries-included static-site generator for Markdown and Obsidian notes";
    homepage = "https://quartz.jzhao.xyz";
    changelog = "https://github.com/jackyzha0/quartz/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "quartz";
    platforms = [ "x86_64-linux" ];
  };
})
