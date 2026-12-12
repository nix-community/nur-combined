const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { test } = require('node:test');
const { runInNewContext } = require('node:vm');

const manifest = JSON.parse(readFileSync('manifest.json', 'utf8'));
const contentScript = manifest.content_scripts.find(({ js }) => js.includes('unhook.js'));

test('the content script hides home before settings load and clears the hide on navigation', async () => {
  assert.equal(contentScript.run_at, 'document_start');

  const classes = new Set();
  const styles = new Map();
  const listeners = new Map();
  const redirects = [];
  const location = {
    href: 'https://www.youtube.com/',
    pathname: '/',
    replace: (url) => redirects.push(url),
  };
  let finishSettingsLoad;
  let settings = {};
  let onSettingsChange;
  const initialSettings = new Promise((resolve) => { finishSettingsLoad = resolve; });

  runInNewContext(readFileSync(contentScript.js[0], 'utf8'), {
    browser: {
      storage: {
        local: { get: () => initialSettings.then(() => settings) },
        onChanged: { addListener: (listener) => { onSettingsChange = listener; } },
      },
    },
    document: {
      documentElement: {
        classList: { add: (name) => classes.add(name), remove: (name) => classes.delete(name) },
        appendChild: (style) => styles.set(style.id, style),
      },
      createElement: () => ({}),
      addEventListener: (name, listener) => listeners.set(name, listener),
      removeEventListener: (name) => listeners.delete(name),
    },
    window: { location, addEventListener() {} },
    localStorage: {
      getItem: () => '{"redirectToSubscriptions":true}',
      setItem() {},
    },
    MutationObserver: class { observe() {} },
  }, { filename: contentScript.js[0] });

  assert.ok(classes.has('unhook-hide-home'));
  assert.match(styles.get('unhook-early-hide').textContent, /visibility: hidden/);
  assert.deepEqual(redirects, []);

  const settle = () => new Promise((resolve) => setImmediate(resolve));
  finishSettingsLoad();
  await settle();
  assert.ok(!classes.has('unhook-hide-home'));
  assert.deepEqual(redirects, []);

  settings = { hideHomeFeed: true, hideShorts: true };
  onSettingsChange();
  await settle();
  assert.ok(classes.has('unhook-hide-home'));
  assert.match(styles.get('unhook-styles').textContent, /ytd-ghost-grid-renderer/);

  location.pathname = '/results';
  location.href = 'https://www.youtube.com/results?search_query=nix';
  listeners.get('yt-navigate-finish')();
  await settle();
  assert.ok(!classes.has('unhook-hide-home'));
  assert.doesNotMatch(styles.get('unhook-styles').textContent, /grid-shelf-view-model/);

  settings = { redirectToSubscriptions: true };
  location.pathname = '/feed/trending';
  location.href = 'https://www.youtube.com/feed/trending';
  listeners.get('yt-navigate-finish')();
  await settle();
  assert.ok(classes.has('unhook-hide-home'));
  assert.deepEqual(redirects, ['https://www.youtube.com/feed/subscriptions']);
});
