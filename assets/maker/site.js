// Search remains entirely on the reader's device. All links work without JS.
(() => {
  'use strict';

  function normal(value) {
    return value.normalize('NFKC').toLocaleLowerCase().replace(/[.\-/]/g, ' ').trim();
  }

  for (const index of document.querySelectorAll('[data-index]')) {
    const tools = index.querySelector('[data-controls]');
    const input = tools.querySelector('input');
    const buttons = Array.from(index.querySelectorAll('[data-filter]'));
    const empty = index.querySelector('[data-empty]');
    const matches = tools.querySelector('[data-status]');
    const items = Array.from(index.querySelectorAll('[data-item]'), el => ({
      el,
      topic: el.dataset.topic,
      text: normal(el.textContent + ' ' + el.dataset.keywords)
    }));
    let filter = '';
    function refresh() {
      const terms = normal(input.value).split(/\s+/).filter(Boolean);
      let count = 0;
      for (const {el, topic, text} of items) {
        const show = (!filter || filter === topic) && terms.every(word => text.includes(word));
        el.hidden = !show;
        if (show) count++;
      }
      buttons.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.filter === filter)));
      matches.textContent = count + ' ' + index.dataset.unit;
      empty.hidden = count !== 0;
    }
    input.addEventListener('input', refresh);
    buttons.forEach(button => button.addEventListener('click', () => {
      filter = button.dataset.filter;
      refresh();
    }));
    index.querySelector('[data-reset]').addEventListener('click', () => {
      input.value = '';
      filter = '';
      refresh();
      input.focus();
    });
    tools.hidden = false;
    refresh();
  }

  function enableCopy(button, message, value, success) {
    if (!button || !message || !navigator.clipboard?.writeText) return;
    let timer;
    button.hidden = false;
    button.addEventListener('click', async () => {
      clearTimeout(timer);
      try {
        await navigator.clipboard.writeText(value);
        message.textContent = success;
      } catch {
        message.textContent = '请手动复制';
      }
      timer = setTimeout(() => { message.textContent = ''; }, 3000);
    });
  }
  enableCopy(document.querySelector('#copy'), document.querySelector('#copy-result'),
    document.querySelector('#email').textContent.trim(), '邮箱已复制');
  enableCopy(document.querySelector('[data-share]'), document.querySelector('[data-result]'),
    location.origin + location.pathname, '链接已复制');
})();
