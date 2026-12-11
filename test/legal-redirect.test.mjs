// Plain node test of functions/legal-redirect.js (no dependencies): node test/legal-redirect.test.mjs
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import assert from 'node:assert/strict';

const src = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'functions', 'legal-redirect.js'), 'utf8');
const handler = new Function(src + '\nreturn handler;')();

const slugs = ['terms', 'privacy', 'cookies', 'refunds', 'legal'];
const hosts = ['inkhk3.org', 'www.inkhk3.org'];
const allowed = new Set(slugs.map((s) => 'https://djedworks.com/' + s));
const mk = (host, uri, querystring = {}) => ({ request: { method: 'GET', uri, querystring, headers: { host: { value: host } } } });

let n = 0;
function t(name, fn) { fn(); n++; console.log('ok   - ' + name); }

for (const host of hosts) {
  for (const slug of slugs) {
    for (const uri of ['/' + slug, '/' + slug + '/']) {
      t(host + ' ' + uri + ' -> 301', () => {
        const r = handler(mk(host, uri));
        assert.equal(r.statusCode, 301);
        assert.equal(r.headers.location.value, 'https://djedworks.com/' + slug);
        assert.equal(r.headers['cache-control'].value, 'max-age=86400');
      });
    }
  }
}
t('query string is dropped', () => {
  const r = handler(mk('inkhk3.org', '/privacy', { a: { value: '1' }, b: { value: 'x', multiValue: [{ value: 'x' }, { value: 'y' }] } }));
  assert.equal(r.statusCode, 301);
  assert.equal(r.headers.location.value, 'https://djedworks.com/privacy');
});

const passthrough = ['/', '/index-abc123.css', '/index-legal.css', '/Privacy', '/TERMS', '/privacy.html', '/privacy/x', '//privacy',
  '/privacy//', '/terms%2F', '/terms%2f', '/constructor', '/__proto__', '/hasOwnProperty', '/privacy ', '/x/privacy', '', undefined, null];
for (const uri of passthrough) {
  for (const host of hosts) {
    t('pass-through ' + JSON.stringify(uri) + ' on ' + host, () => {
      const e = mk(host, uri);
      assert.strictEqual(handler(e), e.request);
    });
  }
}
t('missing uri property passes through', () => {
  const e = { request: { headers: {} } };
  assert.strictEqual(handler(e), e.request);
});
t('Location is only ever one of the five fixed URLs', () => {
  const uris = [...passthrough, ...slugs.flatMap((s) => ['/' + s, '/' + s + '/', '/' + s + '/..', '/' + s + '?x=//evil.com', '/' + s + '%0d%0a'])];
  for (const uri of uris) {
    const r = handler(mk('inkhk3.org', uri, { q: { value: '//evil.com' } }));
    if (r.statusCode !== undefined) assert.ok(allowed.has(r.headers.location.value), String(uri));
  }
});

console.log(n + ' tests passed');
