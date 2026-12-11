#!/usr/bin/env node
// The five legal pages on inkhk3.org are "moved" pages. No dependencies.
//
//   node bin/legal.mjs [--copy] [DIST]   write DIST/<slug> (no extension, no folder; deploy.sh uploads it as text/html,
//                                        so /<slug> works with no CloudFront change) and DIST/index-legal.css
//                                        (default DIST: dist/, which must exist: run after vite build)
//
// The full text lives only in the djedworks.com repo (storskegg/djedworks.com, app/legal) since 2026-12-11 (DJE-310).
// Each page here says so and links to https://djedworks.com/<slug>. No redirect, no script, no inline style.
import { writeFileSync, existsSync, copyFileSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PAGES = [
  ['terms', 'Terms of Use'],
  ['privacy', 'Privacy Notice'],
  ['cookies', 'Cookie Statement'],
  ['refunds', 'Refund Policy'],
  ['legal', 'Legal Notice'],
];
const positional = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const dist = path.resolve(positional[0] ?? path.join(ROOT, 'dist'));
if (!existsSync(dist) || !statSync(dist).isDirectory()) { console.error(`legal: ${dist} does not exist; build first`); process.exit(1); }

const html = (slug, title) => `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>${title} has moved – Ink Ḥkꜣ</title>
<link rel="canonical" href="https://djedworks.com/${slug}">
<link rel="stylesheet" href="/index-legal.css">
<link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/favicon-16x16.png">
</head>
<body>
<main>
<h1>${title} has moved</h1>
<p>The ${title} is now at <a href="https://djedworks.com/${slug}">djedworks.com/${slug}</a>.</p>
</main>
<footer><a href="/">inkhk3.org</a></footer>
</body>
</html>
`;

for (const [slug] of PAGES) {
  if (existsSync(path.join(dist, slug))) { console.error(`legal: ${path.join(dist, slug)} already exists in the build`); process.exit(1); }
}
for (const [slug, title] of PAGES) writeFileSync(path.join(dist, slug), html(slug, title));
copyFileSync(path.join(ROOT, 'legal', 'legal.css'), path.join(dist, 'index-legal.css'));
console.log(`legal: wrote ${PAGES.map(([s]) => s).join(', ')} and index-legal.css into ${path.relative(ROOT, dist) || '.'}`);
