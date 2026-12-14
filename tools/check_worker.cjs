/* Offline unit tests for the rendered service worker. Run with Node 18+. */
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const assert = require('node:assert/strict');

async function check() {
  const output = process.argv[2] || '_site';
  const service = fs.readFileSync(path.join(output, 'sw.min.js'), 'utf8');
  const host = 'https://mbbfm.live';
  const listeners = {};
  const evicted = [];
  const store = new Map();
  const cache = {
    async add(request) { store.set(request.url, new Response('saved')); },
    async put(request, reply) { store.set(request.url, reply); },
    async match(request) { return store.get(request.url)?.clone(); }
  };
  let claimed = false;
  let installed = false;
  let reply;
  let mode;
  const scope = {
    location: {origin: host},
    addEventListener(type, fn) { listeners[type] = fn; },
    clients: {async claim() { claimed = true; }},
    async skipWaiting() { installed = true; }
  };
  vm.runInNewContext(service, {
    URL, Request, Response, self: scope,
    caches: {
      async open() { return cache; },
      async keys() { return ['chirpy-1700000000', 'independent-app']; },
      async delete(id) { evicted.push(id); }
    },
    async fetch(request, options) {
      mode = options.cache;
      if (reply instanceof Error) throw reply;
      return reply.clone();
    }
  });
  async function emit(type, props = {}) {
    const work = [];
    let output;
    listeners[type]({...props, waitUntil(p) { work.push(p); }, respondWith(r) { output = r; }});
    await Promise.all(work);
    return output;
  }
  const current = (endpoint, opts = {}) => emit('fetch', {
    request: {
      url: new URL(endpoint, host).href,
      method: 'GET', mode: 'navigate', destination: 'document', cache: 'default',
      headers: new Headers(), ...opts
    }
  });
  await emit('install');
  assert(installed);
  assert(store.has(host + '/'));
  const home = fs.readFileSync(path.join(output, 'index.html'), 'utf8');
  for (const asset of home.matchAll(/(?:href|src)="(\/assets\/maker\/site\.(?:css|js)[^"]*)"/g)) {
    assert(store.has(host + asset[1]));
  }
  await emit('activate');
  assert(claimed);
  assert.deepEqual(evicted, ['chirpy-1700000000']);
  for (const route of ['/', '/youtube/', '/blog/', '/about/', '/before-you-pay/']) {
    reply = new Response('latest');
    assert.equal(await (await current(route)).text(), 'latest');
    assert.equal(mode, 'no-cache');
    reply = new Error('offline');
    assert.equal(await (await current(route)).text(), 'latest');
    reply = new Response('no such page', {status: 404});
    assert.equal((await current(route)).status, 404);
  }
  reply = new Response('not for storage', {headers: {'Cache-Control': 'no-store'}});
  await current('/');
  assert.equal(await store.get(host + '/').clone().text(), 'latest');
  for (const route of ['/blog/?search=abc', 'https://www.youtube.com/', '/?v=release']) {
    assert.equal(await current(route), undefined);
  }
  for (const opts of [{method: 'POST'}, {cache: 'no-store'}, {headers: new Headers({Range: 'bytes=0-100'})}]) {
    assert.equal(await current('/', opts), undefined);
  }
  console.log('Verified online updates and offline fallback on five routes, 404s, request exclusions and cache scope.');
}
check().catch(error => { console.error(error); process.exitCode = 1; });
