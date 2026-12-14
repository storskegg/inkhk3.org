# inkhk3.org
Source for inkhk3.org website.

There's really not much to see here. There's no front end application. The closest there is to a build process is
the compilation of the SCSS to CSS using npm scripts. I was, however, using this repo as an opportunity to play
with Terraform, which I've never really done before. It's basic...push files to S3, update CloudFront, Route53, etc.

I'm entertained that, given the utter simplicity of the website itself, the terraform scripts represent, as of
2025-12-21, 54% of the repo hahahahaha!!!

## Some Notes

- There are strange Unicode characters used on this site. These characters are used in Egyptian transliteration.
- The title of the site, "Ink Ḥkꜣ," is pronounced "EE-nuk Hekah," and translates to "I am Heka." 
- The quote on the page is from the ancient Egyptian "Book of Amduat," as translated by Robert K. Ritner in his 
  "The Mechanics of Ancient Egyptian Magical Practice," which itself cites Hornung, 1963. I find this statement quite 
  lovely. "May your words occur; may your magic shine."

## Developing

Needs node 26.x. Run these from the project root:

    npx serve        # the font lab (lab/) with live reload: http://127.0.0.1:8081/
    npx serve-dist   # builds, then serves the built site (vite preview): http://127.0.0.1:8080/
    npm run dev      # the site's own dev server (src/, public/): http://127.0.0.1:8083/

`npx serve` runs `vite --config vite.lab.config.mts`: CSS changes in `lab/` are hot-swapped, HTML and JS changes reload
the page. The lab is never built or deployed (see `lab/README.md`). `npm run dev` (alias `npm start`) is the site's dev
server: SCSS is hot-swapped, HTML and JS reload. Neither touches `dist/`. `npx serve` and `npx serve-dist` work because
`package.json` has a `bin` field (`bin/serve.mjs`, `bin/serve-dist.mjs`) that runs the npm scripts of the same name, so
they only work in this project's root (Node 26); elsewhere `npx serve` would fetch the public `serve` package. The npm
scripts do the same: `npm run serve` (alias `npm run lab`) and `npm run serve-dist`. Extra flags pass through, e.g.
`npx serve --port 8090`.

Every build starts by removing `dist/` (`bin/clean.mjs`, run by `build:vite` and again by `deploy.sh`), by the team rule "Clean before every build". `node_modules` stays installed.

## Legal redirects (301)

On the CloudFront distribution, a viewer-request CloudFront Function (`functions/legal-redirect.js`, runtime
cloudfront-js-2.0; Terraform in `redirects.tf`, wired through `viewer_request_function_arn` in `main.tf`) answers
`/terms`, `/privacy`, `/cookies`, `/refunds` and `/legal` (each also with one trailing slash, on `inkhk3.org` and
`www.inkhk3.org`) with a 301 to `https://djedworks.com/<slug>` and `Cache-Control: max-age=86400`. The query string is
dropped. Every other request passes through unchanged (other case, `.html`, sub-paths, `//privacy`, the root, assets).
The Location is one of five constants, never built from the request. The temporary "moved" pages (`bin/legal.mjs`,
`legal/`, `test/legal-moved.sh`) were removed on 2026-12-11 once the 301 was verified live; this build now writes no
extensionless files. The legal text lives in the djedworks.com repo (`app/legal`).
Checks: `node test/legal-redirect.test.mjs` (the function, offline, no dependencies) and `test/legal-redirect-tf.sh`
(greps the Terraform for the resource, runtime, `publish = true`, the `file()` path and the module wiring).

## Terraform hardening awaiting apply (DJE-535)

CAA records (Amazon only, no wildcard), a certificate that names only `www`, a stricter CSP plus a referrer policy, and bucket
versioning with a 30-day expiry of old versions are written in Terraform but **not applied yet**: the user applies them. The
certificate change replaces the ACM certificate. **Before applying, check ACM's own certificate list** (us-east-1): every
certificate under inkhk3.org is Amazon-issued and none is a wildcard. `test/hardening-tf.sh` greps for these changes.

## Deploying

Content is published by `deploy.sh`, not Terraform. Terraform manages only the infrastructure (bucket, CloudFront,
Route53, certificates).

    aws login        # if the source profile's session has expired
    ./deploy.sh                 # builds, then shows a dry run of the S3 sync; changes nothing
    ./deploy.sh --live <hash>   # builds, syncs to S3, invalidates the changed paths in CloudFront, verifies the live site

The dry run ends by printing the manifest of `dist/` (sorted `<sha256>  <key>` lines of every file, extensionless legal
pages included; symlinks and file names outside `[A-Za-z0-9._-/]` are refused) and, as its last line, the exact command
to run, with the manifest hash (sha256 of those lines). `--live` requires that 64-hex hash: with none, a malformed one
or extra arguments it exits 2 before any `aws` call. After the rebuild, a different manifest hash stops everything before
any upload, printing both hashes; `dist/` is checked against the approved hash again right before the first upload and
after the last (a change stops there, and nothing stale is deleted). After the invalidation completes, and before the
delete phase, every manifest key is fetched from `https://inkhk3.org/<key>` (and `/` for `index.html`) with `curl` (no
redirects, status 200, `Accept-Encoding: identity`, timeouts, two retries) and its sha256 compared with the manifest.
Any mismatch, non-200 or curl failure prints each bad key, `LIVE CHECK FAILED`, exits non-zero and deletes nothing. This
check also runs when nothing was uploaded.

The script needs node 26.x (it tries `nvm use` itself) and the `aws` CLI. It runs as the IAM role `web-site-deploy`
(see "Deploy role" below), not as an admin user. It sets content types for fonts and the web
manifest, long immutable caching for the hashed `index-*.js/css`, and a short cache for everything else.

On macOS, Node must be a native arm64 build, never x64 under Rosetta. `npm run build` (via `bin/check-arch.mjs`) and
`deploy.sh` refuse any other; in an arm64 shell (`uname -m` prints arm64), `nvm install 26` installs one.

Order: it uploads without deleting (assets, fonts, then `index.html` last), invalidates CloudFront and waits for that,
checks the live site against the manifest, and only then deletes stale keys, keeping hashed `index-*.js/css` uploaded in the last 24 hours (the previous deploy's pair).
`test/deploy-order.sh` runs `deploy.sh` and `--live` against a fake `aws` (`test/fake-aws.sh`) and a fake `curl`
(`test/fake-curl.sh`) and checks that order; `test/deploy-proof.sh` tests the manifest, the approved hash, the re-checks and
the live check (a one-byte change, a mismatching rebuild, files changed before or after the upload, live mismatch, non-200,
curl error, redirect). They need node 26 and call neither AWS nor the network.

CloudFront compresses at the edge with Brotli and gzip, through the cache policy `inkhk3-org-compressed`
(`modules/cloudfront/main.tf`). woff2 fonts and images are not compressed. The SRI hashes below check the decoded bytes,
so compression doesn't affect them.

### Hidden response headers

The response headers policy (`modules/cloudfront/main.tf`) keeps the site from exposing origin and AWS details. It
replaces `Server: CloudFront` with `Server: inkhk3` (a removed `Server` header would just come back as "CloudFront"),
and strips the S3 origin headers `x-amz-server-side-encryption`, `x-amz-request-id`, `x-amz-id-2` and
`x-amz-version-id`. CloudFront does not allow removing `X-Amz-Cf-*`, `Via` or `X-Amzn-RequestId`, so those remain.

### Version

The version lives only in `package.json` (`version`), as `YYYY.WW.PATCH` (see the team's calendar versioning). The build puts it into the script's first console log, `inkhk3.org <version>`, and it is bumped by hand before a release (`npm version <version> --no-git-tag-version`).
The copyright notice on the next line uses the pen name only, never the author's real name.

### Subresource Integrity

The built page has one script, `credits.js` (it only logs the version, a copyright notice and the credit and licence text to the console, see "Version" and "hierojax" below), and one stylesheet. The `<script type="module">` is the last element in `<body>`: Vite injects it into `<head>` whatever the source says, so a small plugin in `vite.config.mts` (`entry-script-to-body-end`) moves it, and fails the build if it finds not exactly one `<script src>`. The stylesheet stays in `<head>`.

`npm run build` ends with `bin/sri.mjs` (in `postbuild`, after postcss/cssnano, so it hashes the final bytes). In every
`dist/*.html` it adds `integrity="sha384-..."` to each local `<script src>` and stylesheet link (and any
`modulepreload`, or `preload` of a script or style), and keeps `crossorigin`. Everything else in the HTML stays as it
was. The stylesheet is also renamed to `index-<8 chars of its sha384>.css`: Vite names it before postcss rewrites it,
so a name from the pre-postcss bytes could stay the same when cssnano changes, and a browser holding the old immutable
copy would then fail the new hash. The JS keeps its Vite name (nothing rewrites it after the build).

The build fails if a referenced file is missing, a script or stylesheet tag points at another origin, or a `*.js` /
`*.css` in `dist/` is not referenced by such a tag (a future dynamic chunk would otherwise ship unhashed).
`node bin/sri.mjs --check` changes nothing and fails on any wrong or missing hash; `deploy.sh` runs it before any upload.
`test/sri.sh` tests the script on small fake builds.

Fonts are not hashed. `integrity` on a font `<link rel=preload>` was tried (a scratch copy, Playwright engines):
Chromium checks it and blocks the font on a mismatch (the later `@font-face` request reuses the
failed preload, so the site falls back to system serif), but WebKit
and Firefox ignore it: a font with the wrong bytes still renders. It protects one engine and adds a way to break the site
there, so the preloads stay without it.

### One-time migration

The S3 objects used to be Terraform resources. A `removed` block in `modules/S3/main.tf` (with `destroy = false`)
hands them over without deleting anything from the bucket. Once, before the first apply:

1. `terraform plan`, and confirm it says **0 to destroy** (the objects should only be "forgotten").
2. `terraform apply`.

After that, use `./deploy.sh` for all content changes.

### Deploy role

The account is shared with other stacks, so plans, applies and deploys are to run with a limited IAM role
(`web-site-deploy`) instead of an admin user. It lives in its own Terraform root, `deploy-role/`; see
[`deploy-role/README.md`](deploy-role/README.md) for what it allows, the one-time admin apply, and how to verify it.

`deploy.sh` now uses the role: it sets `AWS_PROFILE=web-site-deploy` itself (also for `terraform output`, which reads
the state key `inkhk3.org/*`), stops if that profile is missing, and refuses to run unless `aws sts get-caller-identity`
shows `assumed-role/web-site-deploy`. Add the profile to `~/.aws/config` once:

    [profile web-site-deploy]
    role_arn = arn:aws:iam::076479453187:role/web-site-deploy
    source_profile = default
    region = us-east-2
    duration_seconds = 3600
    source_identity = web-site-deploy

`DEPLOY_PROFILE=<profile> ./deploy.sh` overrides the profile for emergencies; the role check is skipped then.

## TODO

- Implement something esoteric.

## Credits

Please find, below, a list of open source projects that I've used in this project. All copyrights belong to their
respective owners. Anything listed below that is incorporated into this repo may have been modified from its original
form to suit the needs of this project.

- InkHk3 Serif (`InkHk3Serif-Bold.woff2` and `InkHk3Serif-Italic.woff2` in `public/`) is derived from
  [New Athena Unicode](https://apagreekkeys.org/NAUdownload.html) 5.008 by the Society for Classical Studies (formerly the
  American Philological Association), licensed under the SIL Open Font License 1.1, with Reserved Font Name "New Athena
  Unicode". Copyright (c) 2004-2015 Society for Classical Studies (the licence file's line; the font's name table says
  2016-2021). Source: <https://apagreekkeys.org/fonts/NAU5_008.zip> (sha256 `cdfe5c38...6e7bbf1`). The files are
  Modified Versions of `newathuBold5_8.ttf` and `newathuItalic5_8.ttf`, so they carry another name, the reserved
  one not being usable. What changed: the family renamed (the `name` table, plus a modification note in name ID 10),
  and the conversion to woff2 (DSIG dropped, glyf and loca rebuilt, head flag and modified date changed). No
  subsetting, no other change: outlines, hinting, metrics and all other tables are the original's (byte-identical,
  except glyf and loca, which are the same outlines stored again by the converter). `fonts/make-inkhk3-serif.py` makes
  them from the zip (checks its sha256 and that no table of the output contains the old name):
  `python3 -I fonts/make-inkhk3-serif.py NAU5_008.zip public/` (needs fontTools and brotli). The licence text, as the
  original states it, plus the list of changes, is `public/InkHk3Serif-OFL.txt`, served at
  <https://inkhk3.org/InkHk3Serif-OFL.txt>. It sets the title, the quote and the citation (real Unicode
  transliteration: "Ink Ḥkꜣ", U+1E24 and U+A723).
- Mark-Jan Nederhof's [hierojax](https://github.com/nederhof/hierojax) and its NewGardiner font are what the hieroglyph lines are drawn from; only the pre-drawn SVG paths ship. See "hierojax" below.
- The two background images, `public/paper_fff.jpg` and `public/binding_dark2.png`: their original source and licence
  are not known. The site's author has used them for decades.

The title's ꜣ is enlarged (see "The enlarged ꜣ" below). The earlier fonts (Umschrift and others, which nothing used any
more) are no longer in `public/` and no longer credited. Umschrift stays in git history and in the lab
(`lab/README.md`). Six old font files (Caslon Roman, Hieroglyphic Aux and the four Umschrift files) were removed from
`fonts/` on 2026-11-18 because their licences were unknown. All rights reserved: see `LICENSE`; third-party files keep
their own licences (`vendor/LICENSE-hierojax`; `vendor/OFL-NewGardiner.txt`, which covers `vendor/NewGardiner.woff2` (3.09) and the SVG paths drawn from it).

### Fonts

- **The enlarged ꜣ.** InkHk3 Serif's ꜣ is small next to the title's capitals (1.30 x-heights tall, top at 0.80 of the cap
  height); Umschrift's was 1.48 and 0.98. The title's ꜣ is `<span class="aleph">ꜣ</span>`, scaled 1.18
  with a CSS transform (origin: the glyph's left side bearing and the baseline), which does not touch the
  line box or the advance width, so the baseline does not move and ".org" only moves by the span's 0.03em left margin (added because the larger hook otherwise touched the k). The lift was removed at the user's request on 2026-11-09. Tuned in the lab (`lab/README.md`).
- **font-display.** The title uses the family `InkHk3Serif` with `font-display: block`: its width is reserved in
  em (`.title-text`, 5.79em, measured from the rendered title) and its fallback face has InkHk3 Serif's ascent and
  descent, so the invisible-then-swapped title moves nothing. The quote and the citation use `InkHk3SerifText`
  (same files, so one download each) with `font-display: swap`. Both faces are preloaded. Until they arrive the quote
  and citation show in the system serif, then swap to InkHk3 Serif. `optional` was used before; swap was chosen on
  2026-11-09 because Firefox on macOS often kept the fallback under `optional`, so the quote did not get the font.
  The swap moves almost nothing: in Chromium, WebKit and Firefox, at 360 and 1920 px wide, the quote is two lines
  before and after, the card keeps its height, and nothing below the quote moves more than 0.4 px (Firefox
  sub-pixel rounding; Chromium and WebKit 0 px). The title and the hieroglyphs do not move. The quote has no metric-override
  fallback of its own: it would have nothing to correct.
- Only two faces are shipped (Bold: title and quote, the quote's 900 resolves to it; Italic: `<cite>`), 400 KB in all.

### hierojax

The two hieroglyph lines (the title's and the Amduat line) are path SVGs written into `src/index.html`, so the site
ships no hieroglyph font and no hieroglyph code. The page's only script, `src/credits.js`, logs the version and a copyright notice, then the credit and licence
text in `src/credits.txt`, to the browser console; nothing is shown on the page, and the page works without the script. They were drawn by `hieroxide fill` from
[storskegg/rust-hierojax-wasm32](https://github.com/storskegg/rust-hierojax-wasm32) (a Rust port of hierojax), built at
commit 5205bd6, with its `docs/NewGardiner.otf`. Each `<span class="hierojax" data-type="svg" data-standalone="true">`
keeps the line's Unicode in `data-text` and holds one `<svg>`. To regenerate them in place (`hieroxide` is built from
that repo, `NewGardiner.otf` is its `docs/NewGardiner.otf`; rerunning on a filled file gives the same bytes):

    hieroxide fill --font NewGardiner.otf src/index.html -o src/index.html.new && mv src/index.html.new src/index.html

`test/prerender.sh` (run after `npm run build`) checks that `dist/` has exactly one script (last in `<body>`, with integrity), one small JS file whose output is the version line, the copyright line and then `src/credits.txt` (in that order), no NewGardiner font, a `YYYY.WW.PATCH` version in `package.json`, and no trace of the protected real name (whole or any word of it) in any file of `dist/`, nor `"author"` or the repository URL in the JS, that
there are two spans with one `<svg>` each, that `data-text` is the right Unicode, and that the built blocks are the
source's bytes. The CSS the filled spans need is the `.hierojax` rule in `src/style.scss`.

The protected name comes from outside the repo: the environment variable `INKHK3_LEAK_NAMES` (names separated by newlines or commas) if set, else the gitignored file `.leak-names` at the repo root (one name per line; blank lines and `#` lines ignored). Without either, the check fails and says what to create. `package.json`'s `author` is the public pen name and is not protected. There is no CI in this repo; if CI is added, it must set `INKHK3_LEAK_NAMES` from a secret of that name.

`vendor/` holds upstream's files for the font lab only (`lab/fetch-fonts.sh` copies them into `lab/`); the site does not
ship them, and nothing under `src/` or `public/` uses them.

`vendor/hierojax.js` is [hierojax](https://github.com/nederhof/hierojax/tree/da318801e00b10b4b5c5ec8d9cc6f8fddcc9eb5a)
(`docs/hierojax.js` at commit da31880) by Mark-Jan Nederhof, licensed GPL-3.0. `vendor/hierojax.css` is its
`docs/hierojax.css` at the same commit, with the `@font-face` rule removed: the `Hieroglyphic` font is registered only by `vendor/hierojax.js` (see (c)), so it loads once.

Local modifications to `vendor/hierojax.js`; the complete diff is `vendor/hierojax.local.patch` (the file header says how to
apply and regenerate it):

- (a) `PrintedSVG` constructor, right after the `width`/`height` attributes are set: adds a `viewBox` of
  `0 0 width height` and, if `fontSize > 0`, sets the SVG's style width and height in `em` (`size / fontSize`).
  Why: the rendered SVG then scales with the container's font-size after rendering (resize, rotation).
- (b) End of the file: adds a `DOMContentLoaded` listener that calls `hierojax.processFragments()`. Why: upstream leaves
  that call to the page; here it starts automatically.
- (c) Font file name and format, so the font loads once: the `FontFace('Hieroglyphic', ...)` URL in
  `startLoadingFonts()` is `/NewGardiner.woff2` (was `NewGardiner.otf`), `PrintedSVG.EXTERNAL_FONT` is
  `'/NewGardiner.woff2'` (was `'NewGardiner.otf'`), and `PrintedSVG.internalCSS()` says `format('woff2')` (was
  `format('opentype')`). The absolute path is deliberate.
- (d) `vendor/NewGardiner.woff2` is upstream's `docs/NewGardiner.otf` converted to WOFF2 with fontTools
  (`fonttools ttLib.woff2 compress`). No other changes to the font (no subsetting).
- (e) A notice block at the top of `vendor/hierojax.js` and `vendor/hierojax.css` (upstream author, source commit, GPL-3.0,
  modified by this project on 2026-11-18). In the `.js` it is part of `vendor/hierojax.local.patch`; the `.css` has
  no patch (its only other change is the removed `@font-face` rule). The licence text is `vendor/LICENSE-hierojax`.

## Secret check before each commit

`.githooks/pre-commit` scans the added lines of the staged diff and refuses the commit on an AWS access key id or secret access key, a
private key header, a GitHub, Slack or Linear token, or a `NODE_AUTH_TOKEN` with a literal value. It prints the file, the line and the
kind of match, never the value. Turn it on once per clone:

    git config core.hooksPath .githooks

A deliberate test fixture goes through when its line contains `secret-scan: allow`. `.githooks/pre-commit --tree` scans every tracked
file (read-only). The same hook file is kept in the three repos (inkhk3.org, djedworks.com, inkhk3-vault); `test/secret-hook.sh` (djedworks.com: `tests/secret-hook.sh`) tests it in a temp repo.
