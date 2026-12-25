window.tr = ((table) => (english) => table[english] ?? english)(
  JSON.parse(document.getElementById('js-text')?.textContent ?? '{}'),
);

const languageMenu = document.querySelector('details.lang');
document.addEventListener('click', (event) => {
  if (!languageMenu.contains(event.target)) languageMenu.open = false;
});
languageMenu.addEventListener('keydown', (event) => {
  if (event.key !== 'Escape' || !languageMenu.open) return;
  languageMenu.open = false;
  languageMenu.querySelector('summary').focus();
});
