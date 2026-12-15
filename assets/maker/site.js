// Search remains entirely on the reader's device. All links work without JS.
(() => {
  'use strict';

  function normal(value) {
    return value.normalize('NFKC').toLocaleLowerCase().replace(/[.\-/]/g, ' ').trim();
  }

  const inEnglish = document.documentElement.lang === 'en';
  // Only the safety directory uses phrase matching. Never transmit search terms.
  function guideScore(query, text, aliases) {
    const phrase = normal(query).replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
    if (!phrase) return query.trim() ? 0 : 1;
    if (text.includes(phrase)) return 100;
    const tokens = new Set(phrase.replace(/(\p{Script=Han})/gu, ' $1 ').split(/\s+/));
    let score = 0;
    for (const term of aliases) {
      if (term.length < 2 || ['on', 'semasa', 'money', 'pay', 'order'].includes(term)) continue;
      if (/\p{Script=Han}/u.test(term) ? phrase.includes(term) : tokens.has(term)) {
        score += Math.min(5, term.length);
      }
    }
    return score;
  }

  for (const index of document.querySelectorAll('[data-index]')) {
    const tools = index.querySelector('[data-controls]');
    const guides = index.hasAttribute('data-guides');
    const input = tools.querySelector('input[type="search"]');
    const fullText = tools.querySelector('[data-full-text]');
    const buttons = Array.from(index.querySelectorAll('[data-filter]'));
    const empty = index.querySelector('[data-empty]');
    const matches = tools.querySelector('[data-status]');
    const items = Array.from(index.querySelectorAll('[data-item]'), el => ({
      el,
      topic: el.dataset.topic,
      aliases: guides ? new Set(normal(el.dataset.aliases || '').split(/\s+/)) : null,
      text: normal(el.textContent + ' ' + el.dataset.keywords)
    }));
    let filter = '';
    let loaded = false;
    let loading = false;
    function refresh() {
      const terms = normal(input.value).split(/\s+/).filter(Boolean);
      let count = 0;
      const scores = guides && items.map(i => guideScore(input.value, i.text, i.aliases));
      const minScore = guides && Math.max(1, Math.max(...scores) * 0.58);
      for (const [i, {el, topic, text, body, original}] of items.entries()) {
        const missing = terms.filter(word => !text.includes(word));
        const show = guides ? scores[i] >= minScore : (!filter || filter === topic) && (!missing.length ||
          (fullText?.checked && loaded && missing.every(word => body.includes(word))));
        el.hidden = !show;
        if (loaded) {
          el.querySelector('.match')?.remove();
          if (show && missing.length) {
            const start = Math.max(0, body.indexOf(missing[0]) - 16);
            const excerpt = document.createElement('span');
            excerpt.className = 'match';
            excerpt.textContent = (start ? '…' : '') + original.slice(start, start + 64) + (original.length > start + 64 ? '…' : '');
            el.querySelector('a > span').append(excerpt);
          }
        }
        if (show) count++;
      }
      buttons.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.filter === filter)));
      matches.textContent = loading ? '正在载入正文…' : count + ' ' + index.dataset.unit;
      if (guides && inEnglish && count === 1) matches.textContent = '1 guide';
      if (guides) index.querySelector('[data-reset]').hidden = !input.value;
      empty.hidden = loading || count !== 0;
    }
    // Load the existing static index only on request. Search terms stay local.
    fullText?.addEventListener('change', async () => {
      if (!fullText.checked || loaded) return refresh();
      loading = fullText.disabled = true;
      refresh();
      try {
        const response = await fetch(fullText.dataset.fullText, {cache: 'no-cache'});
        if (!response.ok) throw new Error('Search index unavailable');
        const byUrl = new Map((await response.json()).map(row => [row.url, row.content]));
        for (const item of items) {
          const url = item.el.querySelector('a').getAttribute('href');
          item.original = (byUrl.get(url) || '').replace(/\s+/g, ' ').trim();
          item.body = normal(item.original);
        }
        loaded = true;
      } catch {
        fullText.checked = false;
      } finally {
        loading = fullText.disabled = false;
        refresh();
        if (!loaded) matches.textContent = '正文暂时无法载入，仍可搜索标题和标签。';
      }
    });
    input.addEventListener('input', refresh);
    buttons.forEach(button => button.addEventListener('click', () => {
      filter = button.dataset.filter;
      refresh();
    }));
    index.querySelector('[data-reset]').addEventListener('click', () => {
      input.value = '';
      filter = '';
      if (fullText) fullText.checked = false;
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
        message.textContent = inEnglish ? 'Please copy the text manually.' : '请手动复制';
      }
      timer = setTimeout(() => { message.textContent = ''; }, 3000);
    });
  }
  enableCopy(document.querySelector('#copy'), document.querySelector('#copy-result'),
    document.querySelector('#email').textContent.trim(), inEnglish ? 'Email copied' : '邮箱已复制');
  enableCopy(document.querySelector('[data-share]'), document.querySelector('[data-result]'),
    location.origin + location.pathname, inEnglish ? 'Link copied' : '链接已复制');
  for (const group of document.querySelectorAll('[data-phrase]')) {
    enableCopy(group.querySelector('[data-phrase-copy]'), group.querySelector('[data-phrase-result]'),
      group.querySelector('[data-phrase-line]').textContent.trim(), inEnglish ? 'Copied' : '已复制');
  }

  // Readers coming from the original blog may use Chirpy's offline cache.
  // Offer the same refresh action without interrupting a search or a reading.
  const refreshButton = document.querySelector('#refresh-page');
  if (refreshButton && navigator.serviceWorker?.controller) {
    navigator.serviceWorker.getRegistration().then(registration => {
      if (!registration || !registration.active?.scriptURL.endsWith('/sw.min.js')) return;
      const ready = () => { refreshButton.hidden = !registration.waiting; };
      const followInstall = () => {
        const worker = registration.installing;
        if (worker) worker.addEventListener('statechange', ready);
      };
      registration.addEventListener('updatefound', followInstall);
      navigator.serviceWorker.addEventListener('controllerchange', () => {
        refreshButton.hidden = false;
      });
      followInstall();
      ready();
      registration.update().catch(() => {});
      refreshButton.addEventListener('click', () => {
        if (!registration.waiting) return location.reload();
        navigator.serviceWorker.addEventListener('controllerchange', () => location.reload(), {once: true});
        registration.waiting.postMessage('SKIP_WAITING');
      });
    }).catch(() => { /* The static site remains usable without offline storage. */ });
  }
})();
