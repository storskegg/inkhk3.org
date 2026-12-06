// Plain node test of functions/viewer-request.js (no dependencies): node djedworks/tests/viewer-request.test.mjs
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import assert from 'node:assert/strict';

const src = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'functions', 'viewer-request.js'), 'utf8');
const handler = new Function(src + '\nreturn handler;')();

let n = 0;
function t(name, fn) { fn(); n++; console.log('ok   - ' + name); }
const ev = (host, uri, querystring = {}) => ({ request: { method: 'GET', uri, querystring, headers: host === null ? {} : { host: { value: host } } } });
const loc = (r) => r.headers.location.value;

t('www redirects 302 with exact Location and no-store', () => {
  const r = handler(ev('www.djedworks.com', '/terms'));
  assert.equal(r.statusCode, 302);
  assert.equal(loc(r), 'https://djedworks.com/terms');
  assert.equal(r.headers['cache-control'].value, 'no-store');
});
t('www root', () => assert.equal(loc(handler(ev('www.djedworks.com', '/'))), 'https://djedworks.com/'));
t('www host is case-insensitive, port and trailing dot ignored', () => {
  assert.equal(handler(ev('WWW.DjedWorks.com', '/a')).statusCode, 302);
  assert.equal(handler(ev('www.djedworks.com:443', '/a')).statusCode, 302);
  assert.equal(handler(ev('www.djedworks.com.', '/a')).statusCode, 302);
});
t('single query string', () => assert.equal(loc(handler(ev('www.djedworks.com', '/p', { a: { value: '1' } }))), 'https://djedworks.com/p?a=1'));
t('multi-value query string', () => {
  const r = handler(ev('www.djedworks.com', '/p', { a: { value: '1', multiValue: [{ value: '1' }, { value: '2' }] }, b: { value: 'x' } }));
  assert.equal(loc(r), 'https://djedworks.com/p?a=1&a=2&b=x');
});
t('empty query value kept as key=', () => assert.equal(loc(handler(ev('www.djedworks.com', '/p', { a: { value: '' } }))), 'https://djedworks.com/p?a='));
t('no query -> no question mark', () => assert.ok(!loc(handler(ev('www.djedworks.com', '/p', {}))).includes('?')));
for (const uri of ['//evil.com', '///evil.com/x', '/\\evil.com', '\\\\evil.com', '//evil.com/%2f', 'evil.com', '/@evil.com', '/..//evil.com']) {
  t('hostile path ' + JSON.stringify(uri) + ' stays on djedworks.com', () => {
    const l = loc(handler(ev('www.djedworks.com', uri)));
    assert.ok(l.startsWith('https://djedworks.com/'), l);
    assert.equal(new URL(l).hostname, 'djedworks.com');
    assert.ok(!l.slice('https://djedworks.com/'.length).startsWith('/'), l); // no "//" right after the host
  });
}
t('control characters and non-ASCII are percent-encoded', () => {
  const l = loc(handler(ev('www.djedworks.com', '/a b\tcé😀#x')));
  assert.equal(l, 'https://djedworks.com/a%20b%09c%C3%A9%F0%9F%98%80%23x');
  assert.ok(!/[\r\n]/.test(l));
});
t('request input never picks the target host (other Host headers or X-Forwarded-Host)', () => {
  const e = ev('www.djedworks.com', '/x');
  e.request.headers['x-forwarded-host'] = { value: 'evil.com' };
  e.request.headers.location = { value: 'https://evil.com' };
  assert.ok(loc(handler(e)).startsWith('https://djedworks.com/'));
  assert.ok(!/inkhk3/.test(src));
});
t('apex passes through unchanged (same object)', () => {
  const e = ev('djedworks.com', '/terms', { a: { value: '1' } });
  const before = JSON.stringify(e.request);
  assert.equal(handler(e), e.request);
  assert.equal(JSON.stringify(e.request), before);
});
for (const h of ['evil.com', 'www.evil.com', 'wwwdjedworks.com', 'www.djedworks.com.evil.com', 'app.djedworks.com', 'd111111abcdef8.cloudfront.net', '', null]) {
  t('odd host ' + JSON.stringify(h) + ' passes through', () => {
    const e = ev(h, '/x');
    assert.equal(handler(e), e.request);
  });
}
t('following the redirect once reaches a non-redirect (no loop)', () => {
  for (const [uri, qs] of [['/', {}], ['/a/b', { q: { value: '1', multiValue: [{ value: '1' }, { value: '2' }] } }], ['//evil.com', {}]]) {
    const l = new URL(loc(handler(ev('www.djedworks.com', uri, qs))));
    const qsObj = {};
    for (const [k, v] of l.searchParams) { (qsObj[k] ??= { value: v, multiValue: [] }).multiValue.push({ value: v }); }
    const e2 = ev(l.host, l.pathname, qsObj);
    assert.equal(handler(e2), e2.request, 'second hop must pass through');
  }
});
t('percent-encoded values are re-emitted as received (not decoded, not double-encoded)', () => {
  const l = loc(handler(ev('www.djedworks.com', '/a%20b', { q: { value: 'x%20y%26z' } })));
  assert.equal(l, 'https://djedworks.com/a%20b?q=x%20y%26z');
});
t('encoded CR/LF in path and query give no raw CR or LF in Location', () => {
  const l = loc(handler(ev('www.djedworks.com', '/a%0d%0aSet-Cookie:x', { q: { value: 'v%0d%0aX:y' } })));
  assert.ok(!/[\r\n]/.test(l), 'raw CR/LF');
  assert.equal(l, 'https://djedworks.com/a%0d%0aSet-Cookie:x?q=v%0d%0aX:y');
});
t('raw CR/LF in the path is percent-encoded', () => {
  const l = loc(handler(ev('www.djedworks.com', '/a\r\nSet-Cookie:x')));
  assert.ok(!/[\r\n]/.test(l));
  assert.equal(l, 'https://djedworks.com/a%0D%0ASet-Cookie:x');
});
console.log(n + ' tests passed');
