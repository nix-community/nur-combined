#!/usr/bin/env bun
// Render a Markdown file the way GitHub shows it, open it in the default
// browser and print the page's file:// URL.
// Usage: bun open-markdown.mjs [--no-open] <file.md>
//
// The text never leaves the machine: Bun renders it, and the browser loads only
// GitHub's stylesheet from a CDN. The page is written to the user's cache, not
// beside the source, because specs live in a tracked directory. Its name depends
// only on the source path, so a link given earlier shows the latest render.
import { chmodSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const STYLESHEET_URL = "https://cdn.jsdelivr.net/npm/github-markdown-css@5.9.0/github-markdown.css";
const STYLESHEET_INTEGRITY = "sha384-X2shx+NJpjDz2Pj4RRV7UUJWOF5zvFlJ8H8hzDTDEK8HIYY31T157AgGG6Kjq4w0";
// Raw HTML in the source must not run scripts with file:// access.
const CONTENT_SECURITY_POLICY =
  "default-src 'none'; style-src https://cdn.jsdelivr.net 'unsafe-inline'; img-src file: data: https:";
const PAGE_DIRECTORY = join(process.env.XDG_CACHE_HOME || join(homedir(), ".cache"), "agent-ctrl", "markdown-preview");
const FRONTMATTER_PATTERN = /^---\r?\n([\s\S]*?)\r?\n---\r?\n/;
const BROWSER_COMMANDS = { darwin: ["open"], win32: ["explorer.exe"] };
const DEFAULT_BROWSER_COMMAND = ["xdg-open"];

function escapeHtml(text) {
  return Bun.escapeHTML(text);
}

// GitHub shows frontmatter as a table above the document.
function renderFrontmatter(frontmatter) {
  const rows = frontmatter
    .split(/\r?\n/)
    .map((line) => line.match(/^([\w-]+):\s*(.*)$/))
    .filter(Boolean)
    .map(([, key, value]) => `<tr><th>${escapeHtml(key)}</th><td>${escapeHtml(value)}</td></tr>`);
  return rows.length ? `<table>${rows.join("")}</table>` : "";
}

// Bun's own heading ids drop non-ASCII letters; GitHub keeps them.
function addHeadingIds(html) {
  const useCounts = new Map();
  return html.replace(/<h([1-6])>([\s\S]*?)<\/h\1>/g, (_, level, content) => {
    const slug = content
      .replace(/<[^>]+>|&[#\w]+;/g, "")
      .trim()
      .toLowerCase()
      .replace(/[^\p{L}\p{M}\p{N}\s_-]/gu, "")
      .replace(/\s/g, "-");
    const useCount = useCounts.get(slug) ?? 0;
    useCounts.set(slug, useCount + 1);
    return `<h${level} id="${useCount ? `${slug}-${useCount}` : slug}">${content}</h${level}>`;
  });
}

function renderPage(sourcePath, pageUrl) {
  const source = readFileSync(sourcePath, "utf8");
  const frontmatter = source.match(FRONTMATTER_PATTERN);
  const body = frontmatter ? source.slice(frontmatter[0].length) : source;
  const rendered = Bun.markdown.html(body, { autolinks: true, tagFilter: true });
  // <base> resolves relative links and images against the source directory, so
  // links inside the page need the page's own address.
  const content = addHeadingIds(rendered).replaceAll('href="#', `href="${pageUrl}#`);
  const title = body.match(/^#\s+(.+)$/m)?.[1] ?? basename(sourcePath);
  return `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="${CONTENT_SECURITY_POLICY}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<base href="${pathToFileURL(dirname(sourcePath))}/">
<title>${escapeHtml(title)}</title>
<link rel="stylesheet" href="${STYLESHEET_URL}" integrity="${STYLESHEET_INTEGRITY}" crossorigin="anonymous">
<style>
body { margin: 0; background: Canvas; }
@media (prefers-color-scheme: dark) { body { background: #0d1117; } }
.markdown-body { box-sizing: border-box; max-width: 980px; min-height: 100vh; margin: 0 auto; padding: 45px; }
@media (max-width: 767px) { .markdown-body { padding: 15px; } }
</style>
</head>
<body>
<article class="markdown-body">
${frontmatter ? renderFrontmatter(frontmatter[1]) : ""}
${content}
</article>
</body>
</html>
`;
}

function openInBrowser(url) {
  const [command, ...args] = BROWSER_COMMANDS[process.platform] ?? DEFAULT_BROWSER_COMMAND;
  if (!Bun.which(command)) return false;
  Bun.spawn([command, ...args, url], { stdin: "ignore", stdout: "ignore", stderr: "ignore", detached: true }).unref();
  return true;
}

const cliArguments = process.argv.slice(2);
const shouldOpen = !cliArguments.includes("--no-open");
const sourceArguments = cliArguments.filter((argument) => argument !== "--no-open");
if (sourceArguments.length !== 1) {
  console.error("usage: bun open-markdown.mjs [--no-open] <file.md>");
  process.exit(2);
}

const sourcePath = resolve(sourceArguments[0]);
const sourceId = Bun.hash(sourcePath).toString(16);
const pageName = `${basename(dirname(sourcePath))}-${basename(sourcePath, ".md")}-${sourceId}.html`;
const pagePath = join(PAGE_DIRECTORY, pageName);
const pageUrl = pathToFileURL(pagePath).href;

mkdirSync(PAGE_DIRECTORY, { recursive: true });
chmodSync(PAGE_DIRECTORY, 0o700);
writeFileSync(pagePath, renderPage(sourcePath, pageUrl));
console.log(pageUrl);

if (shouldOpen && !openInBrowser(pageUrl)) {
  console.error("warning: no browser opener found; open the URL above by hand");
  process.exit(1);
}
