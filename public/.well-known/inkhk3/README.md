# Signed client-config files

This folder holds the signed binary client-config files that the apps fetch:

- `client-config-staging.bin`
- `client-config-production.bin`

They are signed by the accounts team. Do not edit them, re-encode them, or
change their line endings: they are dropped in exactly as given, and the
bytes served from inkhk3.org must match the bytes in this folder.

Vite copies this folder to `dist/.well-known/inkhk3/`. `deploy.sh` uploads the
`.bin` files with `application/octet-stream` and, after a live deploy, fetches
each one back and compares its SHA-256 with the local file.
