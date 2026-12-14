// Resolves only when the clipboard write succeeds. Keep the legacy fallback
// synchronous with the click, since browsers require a user gesture to copy.
(function () {
  'use strict';

  window.hykuCopyText = function (text, button) {
    if (navigator.clipboard && typeof navigator.clipboard.writeText === 'function') {
      return navigator.clipboard.writeText(text);
    }

    var field = document.createElement('textarea');
    field.value = text;
    field.setAttribute('readonly', '');
    field.style.position = 'fixed';
    field.style.opacity = '0';
    document.body.appendChild(field);

    var copied = false;
    try {
      field.select();
      copied = document.execCommand('copy');
    } catch (error) {
      copied = false;
    } finally {
      document.body.removeChild(field);
      button.focus();
    }

    return copied ? Promise.resolve() : Promise.reject(new Error('Clipboard copy failed'));
  };
})();
