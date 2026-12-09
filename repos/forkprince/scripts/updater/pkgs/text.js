const PERCENT_OR_UNSAFE = /%[0-9a-fA-F]{2}|[^A-Za-z0-9\-._~:/?#[\]@!$&'()*+,;=]/gu;

function normalize(url) {
  return url.replace(PERCENT_OR_UNSAFE, (match) => match.startsWith("%") && match.length === 3 ? match.toUpperCase() : encodeURIComponent(match));
}

function slug(text) {
  let name = text.split("/").pop() || "";

  try {
    name = decodeURIComponent(name);
  } catch {}

  name = name
    .replace(/[^a-zA-Z0-9+._?=-]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .toLowerCase();

  return name === "." || name === ".." ? "" : name;
}

function apply(template, substitutions) {
  if (!template || !substitutions) return template;

  let replaced = template;

  for (const [i, sub] of substitutions.entries())
    replaced = replaced.replace(new RegExp(`\\{${i}\\}`, "g"), sub);

  return replaced;
}

module.exports = {
  normalize,
  slug,
  apply
}
