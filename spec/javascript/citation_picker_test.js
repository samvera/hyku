// Run with: node --test spec/javascript/citation_picker_test.js
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const assets = path.join(__dirname, '../../app/assets/javascripts');

function setup(clipboard, fallbackResult = false) {
  const listeners = {};
  let fallbackText;
  let focused = false;
  let temporaryField;
  const button = {
    hidden: false,
    classList: { toggle() {} },
    addEventListener(name, handler) { listeners[name] = handler; },
    focus() { focused = true; }
  };
  const status = { hidden: true };
  const root = {
    querySelector(selector) {
      return {
        '[data-citation-copy]': button,
        '[data-citation-copied]': status,
        '[data-citation-text]:not([hidden])': { textContent: '  Citation text  ' }
      }[selector];
    }
  };
  const document = {
    addEventListener(name, handler) { listeners[name] = handler; },
    querySelectorAll: () => [root],
    createElement: () => ({ style: {}, setAttribute() {}, select() {} }),
    body: {
      appendChild(field) { temporaryField = field; },
      removeChild() { temporaryField = undefined; }
    },
    execCommand(command) {
      assert.equal(command, 'copy');
      fallbackText = temporaryField.value;
      return fallbackResult;
    }
  };
  const window = { setTimeout() {}, clearTimeout() {} };
  const context = vm.createContext({ document, window, navigator: { clipboard } });
  for (const name of ['copy_text.js', 'citation_picker.js']) {
    const file = path.join(assets, name);
    if (fs.existsSync(file)) vm.runInContext(fs.readFileSync(file, 'utf8'), context, { filename: name });
  }
  listeners.DOMContentLoaded();
  return { click: () => listeners.click(), button, status, fallback: () => ({ fallbackText, focused, temporaryField }) };
}

const flush = () => new Promise(setImmediate);

test('only shows Copied once the clipboard confirms the write', async () => {
  let finish;
  const { click, status } = setup({ writeText(text) {
    assert.equal(text, 'Citation text');
    return new Promise(resolve => { finish = resolve; });
  } });
  click();
  assert.equal(status.hidden, true);
  finish();
  await flush();
  assert.equal(status.hidden, false);
});

test('a failed write does not show Copied', async () => {
  const { click, status } = setup({ writeText: () => Promise.reject(new Error('denied')) });
  click();
  assert.equal(status.hidden, true);
  await flush();
  assert.equal(status.hidden, true);
});

test('copies and restores focus when the Clipboard API is unavailable', async () => {
  const { click, button, status, fallback } = setup(undefined, true);
  assert.equal(button.hidden, false);
  click();
  await flush();
  assert.equal(status.hidden, false);
  assert.deepEqual(fallback(), { fallbackText: 'Citation text', focused: true, temporaryField: undefined });
});

test('a failed legacy write cleans up without showing Copied', async () => {
  const { click, status, fallback } = setup(undefined);
  click();
  await flush();
  assert.equal(status.hidden, true);
  assert.deepEqual(fallback(), { fallbackText: 'Citation text', focused: true, temporaryField: undefined });
});

for (const latestSucceeds of [true, false]) {
  test(`only the latest attempt controls feedback when it ${latestSucceeds ? 'succeeds' : 'fails'}`, async () => {
    const pending = [];
    const { click, status } = setup({ writeText: () => new Promise((resolve, reject) => pending.push({ resolve, reject })) });
    click();
    click();
    const [older, latest] = pending;
    if (latestSucceeds) latest.resolve();
    else latest.reject(new Error('denied'));
    await flush();
    assert.equal(status.hidden, !latestSucceeds);

    if (latestSucceeds) older.reject(new Error('denied'));
    else older.resolve();
    await flush();
    assert.equal(status.hidden, !latestSucceeds);
  });
}
