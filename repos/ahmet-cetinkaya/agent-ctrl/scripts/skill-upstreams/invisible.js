// Characters that a terminal or a diff does not show but a model reads: default ignorable
// code points (zero-width, bidirectional, tags, variation selectors), line separators, controls.
// The emoji selector U+FE0F is normal after an emoji.
const INVISIBLE_PATTERN = /(?<!\p{Emoji})\uFE0F|[[\p{Default_Ignorable_Code_Point}\u2028\u2029\p{Cc}]--[\t\n\uFE0F]]/gv;

export function findInvisible(text) {
  return [...new Set(text.match(INVISIBLE_PATTERN) ?? [])].map(nameCharacter);
}

export function escapeInvisible(text) {
  return text.replace(/[\t\n]/g, " ").replace(INVISIBLE_PATTERN, (character) => `<${nameCharacter(character)}>`);
}

function nameCharacter(character) {
  return `U+${character.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")}`;
}
