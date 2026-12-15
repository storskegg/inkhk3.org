# inkhk3.org

Team rules: ~/.claude-shared/inkhk3/notes/decisions.md; it wins where this file disagrees.

The inkhk3.org site: a small static page built with Vite and Sass (no front-end framework), its Terraform
infrastructure and its deploy script. Keep the repo free of anything private (keys, account ids, tfvars, emails).
Public copyright and author name: "Fra. M.H.B.N.M.".

## Layout
- `src/`, `public/`: the site (HTML, SCSS, JS) and static assets. `fonts/`, `vendor/`: fonts and the hierojax files.
- `bin/`: build helpers (`clean.mjs`, `check-arch.mjs`, `sri.mjs`) and the `serve`/`serve-dist` launchers.
- `lab/`: font lab (never built or deployed). `theme-lab/`: separate theme lab with its own `package.json`.
- `functions/`: the CloudFront viewer-request function (`legal-redirect.js`).
- `test/`: shell and node tests. `.githooks/`: pre-commit secret check.
- Terraform: root `*.tf` and `modules/` (S3, CloudFront, Route 53); `deploy-role/` (deploy IAM role, with tests);
  `tf-state/` (state backend). Each has its own README.

## Commands (repo root; node >=26.13.0 <27 per `.nvmrc`, npm >=11.20)
- Install: `npm ci`.
- `npm run dev`: dev server (127.0.0.1:8083). `npm run lab`: font lab. `npm run serve-dist`: build, then `vite preview`.
- `npm run build`: `check-arch.mjs`, clean `dist/`, vite build, postcss (autoprefixer, cssnano), SRI hashing. Output is `dist/`.
- Tests are plain scripts, no runner: `node test/legal-redirect.test.mjs`, `bash test/sri.sh`, and the other `test/*.sh`
  (deploy order and proof, prerender, hardening, secret hook). They use fakes: no network, no AWS.
- Terraform tests: `terraform init -backend=false -lockfile=readonly && terraform test` in `deploy-role/` (see its README).

## Deploy and infra
- `./deploy.sh`: builds and does a dry run, printing the manifest hash and the exact live command.
  `./deploy.sh --live <hash>`: uploads only if `dist/` still matches that hash, invalidates CloudFront, verifies the live site.
