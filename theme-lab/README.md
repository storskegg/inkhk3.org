# Theme lab (DJE-303)

A local lab for trying elemental colour palettes (BG, Fire, Water, Air, Earth), all from the Material Design 2014 swatches.

**Never deployed.** It lives outside the site build: the root `npm run build` does not touch it.

Run it from the repo root:

    npm --prefix theme-lab run dev      # http://localhost:5303/

Other scripts: `npm --prefix theme-lab test` (palette, Material-name and WCAG contrast tests) and `npm --prefix theme-lab run build`.

Every element colour must reach 4.5:1 (WCAG 2.x) against its palette BG; the tests fail otherwise.
