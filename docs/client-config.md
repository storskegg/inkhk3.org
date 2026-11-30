# Signed client-config files

The site serves two signed binary files, byte-exact:

- `/.well-known/inkhk3/client-config-staging.bin`
- `/.well-known/inkhk3/client-config-production.bin`

They are signed by the accounts team. Do not edit them, re-encode them, or
change their line endings: they are dropped in exactly as given.

## Where they live

Put them in `public/.well-known/inkhk3/` (the folder does not exist until the
first file arrives; create it). Vite copies it to `dist/.well-known/inkhk3/`.
Nothing but `*.bin` may be in that folder: everything in it is served. This
document lives here in `docs/` for that reason.

**Commit the .bin files.** `deploy.sh` deletes every bucket key that is not in
`dist/`, so a file that was uploaded from an uncommitted working copy is
deleted by the next deploy from a fresh checkout. `.gitattributes` marks
`public/.well-known/inkhk3/*.bin` as `binary`, so git never converts them.

## Deploy

`deploy.sh` uploads the `.bin` files in their own pass with
`application/octet-stream` and `public, max-age=300`. After the live deploy,
the CloudFront invalidation wait and the stale-object delete, `verify_bins`
fetches each `.bin` from https://inkhk3.org and compares its SHA-256 with the
local file; it also fails if the response has a `Content-Encoding`. Because it
runs after the invalidation wait, a replaced file is checked fresh, not from
the edge cache.
