#!/usr/bin/env node
// Legal pages. No dependencies.
//
//   node bin/legal.mjs                     legal/src/*.md + legal/values.json -> legal/<slug>/index.html
//   node bin/legal.mjs --copy [DIST]       copy the generated pages into DIST (default dist/) after vite build:
//                                          DIST/<slug> (no extension, no folder; deploy.sh uploads it as text/html,
//                                          so /<slug> works with no CloudFront change) and DIST/index-legal.css
//   node bin/legal.mjs --values FILE       another values file (tests, scratch runs)
//
// The Markdown is the approved text from the accounts repo (legal/SOURCE). It is rendered as it is, except for
// what legal/values.json lists explicitly (no guessing by pattern): placeholders -> values, "notes" (text for
// counsel/reviewers) removed, "omitLine" (a line whose value is not known) removed whole, "dropParagraphs",
// "dropSections", "renameHeadings". Sections left without any content are dropped.
// The build FAILS if a built page still has "{{", "[...]" (not a link), a null value in use, a style attribute
// or <style>, or a forbidden word. Pages in "exclude" are not built.
import { readFileSync, writeFileSync, mkdirSync, rmSync, existsSync, copyFileSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const LEGAL = path.join(ROOT, 'legal');
const args = process.argv.slice(2);
const COPY = args.includes('--copy');
const vi = args.indexOf('--values');
const VALUES = path.resolve(vi >= 0 ? args[vi + 1] : path.join(LEGAL, 'values.json'));
const positional = args.filter((a, i) => !a.startsWith('--') && args[i - 1] !== '--values');
const cfg = JSON.parse(readFileSync(VALUES, 'utf8'));
const slugs = Object.keys(cfg.pages);
const built = slugs.filter((s) => !cfg.exclude.includes(s));
const errors = [];
const fail = (m) => errors.push(m);

if (COPY) {
  const dist = path.resolve(positional[0] ?? path.join(ROOT, 'dist'));
  if (!existsSync(dist) || !statSync(dist).isDirectory()) { console.error(`legal: ${dist} does not exist; build first`); process.exit(1); }
  for (const s of built) {
    const src = path.join(LEGAL, s, 'index.html');
    if (!existsSync(src)) { console.error(`legal: ${src} missing; run bin/legal.mjs first`); process.exit(1); }
    if (existsSync(path.join(dist, s))) { console.error(`legal: ${path.join(dist, s)} already exists in the build`); process.exit(1); }
    copyFileSync(src, path.join(dist, s));
  }
  copyFileSync(path.join(LEGAL, 'legal.css'), path.join(dist, 'index-legal.css'));
  console.log(`legal: copied ${built.join(', ')} and index-legal.css into ${path.relative(ROOT, dist) || '.'}`);
  process.exit(0);
}

// ---- helpers ----------------------------------------------------------------------------------------------
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const BRACKET = /\[[^\[\]]*\](?!\()/g;

function inline(raw) {
  // split on code spans first: nothing inside a span is interpreted
  const parts = raw.split(/(`[^`]*`)/);
  return parts.map((p) => {
    if (p.startsWith('`') && p.endsWith('`') && p.length > 1) return '<code>' + esc(p.slice(1, -1)) + '</code>';
    let t = esc(p);
    t = t.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, txt, url) => `<a href="${url}">${txt}</a>`);
    t = t.replace(/(^|[\s(])(https:\/\/[^\s<)]*[^\s<).,;])/g, (_, pre, url) => `${pre}<a href="${url}">${url}</a>`);
    t = t.replace(/\*\*([^*]+?)\*\*/g, '<strong>$1</strong>');
    t = t.replace(/\*([^*\s][^*]*?)\*/g, '<em>$1</em>');
    return t;
  }).join('');
}

const startsBlock = (l) => /^(#{1,4} |>|\s*[-*] |\s*\d+\. |\|)/.test(l) || /^---+\s*$/.test(l);

function parse(lines) {
  const blocks = [];
  for (let i = 0; i < lines.length;) {
    const l = lines[i];
    if (!l.trim()) { i++; continue; }
    let m;
    if ((m = /^(#{1,4}) (.*)$/.exec(l))) { blocks.push({ t: 'h', level: m[1].length, text: m[2].trim() }); i++; continue; }
    if (/^---+\s*$/.test(l)) { i++; continue; } // horizontal rules were separators for the reviewers
    if (l.startsWith('>')) {
      const q = [];
      while (i < lines.length && lines[i].startsWith('>')) q.push(lines[i++].replace(/^>\s?/, ''));
      blocks.push({ t: 'q', text: q.join(' ') });
      continue;
    }
    if (l.startsWith('|')) {
      const rows = [];
      while (i < lines.length && lines[i].startsWith('|')) rows.push(lines[i++]);
      const cells = (r) => r.trim().replace(/^\||\|$/g, '').split('|').map((c) => c.trim());
      const sep = rows.length > 1 && /^\|?\s*:?-+/.test(rows[1]) && cells(rows[1]).every((c) => /^:?-+:?$/.test(c));
      blocks.push({ t: 'table', head: cells(rows[0]), body: rows.slice(sep ? 2 : 1).map(cells) });
      continue;
    }
    if (/^\s*([-*]|\d+\.) /.test(l)) {
      const items = [];
      while (i < lines.length && /^\s*([-*]|\d+\.) /.test(lines[i])) {
        const mm = /^(\s*)([-*]|\d+\.) (.*)$/.exec(lines[i++]);
        items.push({ indent: mm[1].length, ordered: /\d/.test(mm[2]), text: mm[3] });
      }
      blocks.push({ t: 'list', items });
      continue;
    }
    const p = [];
    while (i < lines.length && lines[i].trim() && (p.length === 0 || !startsBlock(lines[i]))) p.push(lines[i++].trim());
    blocks.push({ t: 'p', text: p.join(' ') });
  }
  return blocks;
}

function renderList(items) {
  let out = '';
  const stack = []; // {indent, tag}
  const open = (it) => { const tag = it.ordered ? 'ol' : 'ul'; stack.push({ indent: it.indent, tag }); out += `<${tag}>\n`; };
  items.forEach((it, idx) => {
    if (!stack.length) open(it);
    else if (it.indent > stack.at(-1).indent) { out = out.replace(/<\/li>\n$/, '\n'); open(it); }
    else {
      while (stack.length > 1 && it.indent < stack.at(-1).indent) { const s = stack.pop(); out += `</${s.tag}>\n</li>\n`; }
    }
    out += `<li>${inline(it.text)}`;
    const next = items[idx + 1];
    if (!next || next.indent <= it.indent) out += '</li>\n';
  });
  while (stack.length) { const s = stack.pop(); out += `</${s.tag}>\n` + (stack.length ? '</li>\n' : ''); }
  return out;
}

function render(b) {
  switch (b.t) {
    case 'h': return `<h${b.level}>${inline(b.text)}</h${b.level}>\n`;
    case 'p': return `<p>${inline(b.text)}</p>\n`;
    case 'q': return `<blockquote><p>${inline(b.text)}</p></blockquote>\n`;
    case 'list': return renderList(b.items);
    case 'table':
      return '<div class="table"><table>\n<thead><tr>' + b.head.map((c) => `<th scope="col">${inline(c)}</th>`).join('') + '</tr></thead>\n<tbody>\n'
        + b.body.map((r) => '<tr>' + r.map((c) => `<td>${inline(c)}</td>`).join('') + '</tr>\n').join('') + '</tbody>\n</table></div>\n';
  }
}

// ---- one page ---------------------------------------------------------------------------------------------
function buildPage(slug) {
  const page = cfg.pages[slug];
  const where = `${slug}`;
  let lines = readFileSync(path.join(LEGAL, 'src', page.source), 'utf8').split('\n');
  // everything above the first "---" is a preamble for the reviewers (draft line, notes, title, pointers) and is never published
  const rule = lines.findIndex((l) => /^---+\s*$/.test(l));
  if (rule < 0) { fail(`${where}: no "---" line in ${page.source}; cannot tell the preamble from the text`); return { html: '', dropped: [], warns: [], omitted: [] }; }
  lines = lines.slice(rule + 1);
  const omitted = lines.filter((l) => cfg.omitLine.some((o) => l.includes(o)));
  lines = lines.filter((l) => !cfg.omitLine.some((o) => l.includes(o)));
  lines = lines.filter((l) => !cfg.dropParagraphs.some((d) => l.startsWith(d)));
  lines = lines.map((l0) => {
    let l = l0;
    for (const n of cfg.notes) l = l.split(`**${n}**`).join('').split(' ' + n).join('').split(n).join('');
    if (l !== l0 && /^\s*([-*]\s*)?$/.test(l)) return ''; // the line was nothing but a note
    return l;
  });
  // placeholders and {{keys}}
  const used = new Set();
  const sub = (key, l) => {
    used.add(key);
    const v = cfg.values[key];
    if (v === null || v === undefined) { fail(`${where}: value "${key}" is ${v === null ? 'null' : 'missing'} but the page uses it`); return `{{${key}}}`; }
    return String(v);
  };
  lines = lines.map((l) => {
    for (const [ph, key] of Object.entries(cfg.placeholders)) if (l.includes(ph)) l = l.split(ph).join(sub(key, l));
    return l.replace(/\{\{(\w+)\}\}/g, (m, key) => (key in cfg.values ? sub(key, l) : m));
  });
  // linkify: the first plain occurrence of the phrase becomes a link, words unchanged; only if the target page is built
  for (const lk of cfg.linkify ?? []) {
    if (lk.page !== slug || !built.includes(lk.href.replace(/^\//, ''))) continue;
    const i = lines.findIndex((l) => l.includes(lk.text));
    if (i < 0) { fail(`${where}: linkify text "${lk.text}" not found`); continue; }
    lines[i] = lines[i].replace(lk.text, `[${lk.text}](${lk.href})`);
  }
  let blocks = parse(lines);
  // the title: the first "# " heading after the rule, else the title in values.json
  const firstH1 = blocks.findIndex((b) => b.t === 'h' && b.level === 1);
  let title = page.title;
  if (firstH1 >= 0) { title = blocks[firstH1].text; blocks.splice(firstH1, 1); }
  // drop sections named in dropSections (heading and everything to the next heading of the same or higher level)
  for (let i = 0; i < blocks.length; i++) {
    const b = blocks[i];
    if (b.t === 'h' && cfg.dropSections.includes(b.text)) {
      let j = i + 1;
      while (j < blocks.length && !(blocks[j].t === 'h' && blocks[j].level <= b.level)) j++;
      blocks.splice(i, j - i); i--;
    }
  }
  for (const b of blocks) if (b.t === 'h' && cfg.renameHeadings[b.text]) b.text = cfg.renameHeadings[b.text];
  // a heading with nothing under it (its notes were removed) goes too, repeatedly
  const dropped = [];
  for (let again = true; again;) {
    again = false;
    for (let i = 0; i < blocks.length; i++) {
      const b = blocks[i];
      if (b.t !== 'h') continue;
      const nx = blocks[i + 1];
      if (!nx || (nx.t === 'h' && nx.level <= b.level)) { dropped.push(b.text); blocks.splice(i, 1); again = true; break; }
    }
  }
  const subtitle = cfg.subtitle.replace(/\{\{(\w+)\}\}/g, (m, key) => sub(key));
  const body = `<h1>${esc(title)}</h1>\n<p class="subtitle">${esc(subtitle)}</p>\n` + blocks.map(render).join('');
  const meta = cfg.banner ? '<meta name="robots" content="noindex">\n' : '';
  const banner = cfg.banner ? `<div class="banner" role="note">${esc(cfg.banner_text)}</div>\n` : '';
  const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
${meta}<title>${esc(title)} – Ink Ḥkꜣ</title>
<link rel="stylesheet" href="/index-legal.css">
<link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/favicon-16x16.png">
</head>
<body>
${banner}<main>
${body}</main>
<footer><a href="/">inkhk3.org</a></footer>
</body>
</html>
`;
  // ---- the guard ----
  if (html.includes('{{') || html.includes('}}')) fail(`${where}: "{{" or "}}" left in the page`);
  for (const m of html.matchAll(BRACKET)) fail(`${where}: bracket left in the page: ${m[0].slice(0, 80)}`);
  if (/\sstyle\s*=/i.test(html) || /<style\b/i.test(html)) fail(`${where}: inline style`);
  if (/<script\b/i.test(html)) fail(`${where}: script`);
  const text = html.replace(/<[^>]*>/g, ' ');
  for (const re of [/Anthropic/, /Claude/, /\bAI\b/, /artificial intelligence/i]) {
    const m = re.exec(text);
    if (m) fail(`${where}: forbidden word "${m[0]}"`);
  }
  // warn-level scan (never fails): reviewer or internal wording that may not belong in a public text
  const warns = [];
  const flat = text.replace(/\s+/g, ' ');
  for (const [src, flags] of cfg.warnPatterns) {
    for (const m of flat.matchAll(new RegExp(src, 'g' + flags))) {
      warns.push(`${m[0]}: ...${flat.slice(Math.max(0, m.index - 50), m.index)}[${m[0]}]${flat.slice(m.index + m[0].length, m.index + m[0].length + 50)}...`);
    }
  }
  return { html, dropped, warns, omitted };
}

// ---- main -------------------------------------------------------------------------------------------------
for (const s of slugs) rmSync(path.join(LEGAL, s), { recursive: true, force: true }); // excluded pages leave nothing behind
const out = [];
for (const s of built) out.push([s, buildPage(s)]);
if (errors.length) {
  console.error(`legal: FAILED (${errors.length})`);
  for (const e of errors) console.error('  - ' + e);
  process.exit(1);
}
for (const [s, r] of out) {
  mkdirSync(path.join(LEGAL, s), { recursive: true });
  writeFileSync(path.join(LEGAL, s, 'index.html'), r.html);
  console.log(`legal: ${s}${r.dropped.length ? ` (empty sections dropped: ${r.dropped.join('; ')})` : ''}`);
  for (const o of r.omitted) console.log(`  omitted line: ${o.trim().slice(0, 90)}`);
  for (const w of r.warns) console.log(`  warn ${s}: ${w}`);
}
console.log(`legal: built ${built.join(', ')}; excluded ${cfg.exclude.join(', ') || 'none'}`);
