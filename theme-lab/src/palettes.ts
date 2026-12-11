import { swatch, type Swatch } from './material'
import { contrast } from './contrast'

export type Mode = 'light' | 'dark'
export type Element = 'fire' | 'water' | 'air' | 'earth'
export const ELEMENTS: Element[] = ['fire', 'water', 'air', 'earth']

export type PaletteDef = {
  id: string
  name: string
  mode: Mode
  blurb: string
  bg: string
  fire: string
  water: string
  air: string
  earth: string
  notes: Record<Element, string>
}

export type Palette = {
  id: string
  name: string
  mode: Mode
  blurb: string
  bg: Swatch
  colors: Record<Element, Swatch>
  notes: Record<Element, string>
}

// Each colour is a Material Design 2014 swatch, named as in the spec. Light palettes put dark, saturated
// shades on a pale ground; dark palettes put light shades on a deep ground. Every element colour must
// reach 4.5:1 against the BG (palettes.test.ts enforces it).
const DEFS: PaletteDef[] = [
  // ---------------------------------------------------------------- light
  {
    id: 'parchment', name: 'Parchment', mode: 'light', blurb: 'Warm paper, brick and indigo ink.',
    bg: 'Amber 50', fire: 'Deep Orange 900', water: 'Indigo 800', air: 'Deep Purple 500', earth: 'Brown 700',
    notes: {
      fire: 'Burnt brick, the red-orange of a kiln and a sealing-wax flame.',
      water: 'Deep indigo, the ink that fills a well.',
      air: 'Violet haze of an evening sky, a lighter mood than the blue beside it.',
      earth: 'Tilled brown soil, the colour of a leather binding.',
    },
  },
  {
    id: 'salt-flat', name: 'Salt Flat', mode: 'light', blurb: 'Bright white ground, lagoon and olive-gold.',
    bg: 'White', fire: 'Red 800', water: 'Teal 800', air: 'Lime 900', earth: 'Brown 600',
    notes: {
      fire: 'A clear signal red, hot against the white glare.',
      water: 'Teal of a shallow lagoon, cooler and greener than sky blue.',
      air: 'Olive-gold, the yellow family in a shade that still reads as text.',
      earth: 'Warm clay brown, baked ground at the lagoon edge.',
    },
  },
  {
    id: 'meadow-mist', name: 'Meadow Mist', mode: 'light', blurb: 'Pale green morning, deep blue and orange.',
    bg: 'Light Green 50', fire: 'Deep Orange 900', water: 'Blue 900', air: 'Purple 700', earth: 'Green 900',
    notes: {
      fire: 'A poppy at dawn, orange with red in it.',
      water: 'Deep river blue, the darkest shade of the sky it reflects.',
      air: 'Heather purple, wind over a hillside.',
      earth: 'Pine green, the heavy ground-cover of the field.',
    },
  },
  {
    id: 'rose-quartz', name: 'Rose Quartz', mode: 'light', blurb: 'Blush ground, ember red, violet and sage.',
    bg: 'Pink 50', fire: 'Red 900', water: 'Indigo 700', air: 'Purple 800', earth: 'Green 900',
    notes: {
      fire: 'Garnet red, a coal held in the hand.',
      water: 'Midnight indigo, still deep water.',
      air: 'Plum-violet, the lilac of a dusk breeze.',
      earth: 'Dark green moss in the cracks of the stone.',
    },
  },
  {
    id: 'blue-hour', name: 'Blue Hour', mode: 'light', blurb: 'Cool mist grey, a chilled slate look.',
    bg: 'Blue Grey 50', fire: 'Deep Orange 900', water: 'Cyan 900', air: 'Deep Purple 600', earth: 'Brown 700',
    notes: {
      fire: 'A single orange lamp in a grey harbour.',
      water: 'Deep cyan, the green-blue of cold sea.',
      air: 'Cool violet, the upper sky before night.',
      earth: 'Wet-bark brown against the mist.',
    },
  },
  {
    id: 'dune-noon', name: 'Dune Noon', mode: 'light', blurb: 'Sunlit sand, ember, oasis and mirage violet.',
    bg: 'Yellow 50', fire: 'Red 900', water: 'Teal 900', air: 'Deep Purple 700', earth: 'Brown 800',
    notes: {
      fire: 'Midday sun on red rock.',
      water: 'Oasis teal, the only cool colour in the dunes.',
      air: 'Mirage violet, the heat shimmer seen at the horizon.',
      earth: 'Dark umber, rock in the shade of a dune.',
    },
  },
  // ---------------------------------------------------------------- dark
  {
    id: 'night-sky', name: 'Night Sky', mode: 'dark', blurb: 'Deep violet dark, a star-chart palette.',
    bg: 'Deep Purple 900', fire: 'Deep Orange 300', water: 'Cyan 300', air: 'Yellow 200', earth: 'Light Green 300',
    notes: {
      fire: 'Mars glowing orange over the horizon.',
      water: 'Cyan like moonlight on a lake.',
      air: 'Pale star-yellow, the airy and the bright of the classical tradition.',
      earth: 'Fresh leaf green, the one living thing under the stars.',
    },
  },
  {
    id: 'slate', name: 'Slate', mode: 'dark', blurb: 'Blue-grey dark, quiet and technical.',
    bg: 'Blue Grey 900', fire: 'Orange 400', water: 'Light Blue 300', air: 'Deep Purple A100', earth: 'Green 300',
    notes: {
      fire: 'Warm orange, a status light on a cold panel.',
      water: 'Light blue, a clear sky-reflecting surface.',
      air: 'Lavender accent, light and weightless.',
      earth: 'Soft green, lichen on the slate.',
    },
  },
  {
    id: 'ink', name: 'Ink', mode: 'dark', blurb: 'True black, bright pigments, like a lit manuscript.',
    bg: 'Black', fire: 'Red 400', water: 'Blue 300', air: 'Amber 200', earth: 'Light Green 400',
    notes: {
      fire: 'Cinnabar red, the old rubric colour.',
      water: 'Lapis blue lightened for the dark page.',
      air: 'Pale gold leaf, the airy yellow of illumination.',
      earth: 'Verdigris-green of a copper-pigment leaf.',
    },
  },
  {
    id: 'forest-floor', name: 'Forest Floor', mode: 'dark', blurb: 'Green-black canopy and warm lights.',
    bg: 'Green 900', fire: 'Orange 300', water: 'Cyan 200', air: 'Yellow 100', earth: 'Brown 100',
    notes: {
      fire: 'Campfire orange between the trunks.',
      water: 'Cool cyan of a spring in the shade.',
      air: 'Pale yellow light through the leaves.',
      earth: 'Light soil brown, bark and path.',
    },
  },
  {
    id: 'ember', name: 'Ember', mode: 'dark', blurb: 'Dark brown hearth, glowing coals and pale steam.',
    bg: 'Brown 900', fire: 'Deep Orange 300', water: 'Light Blue 200', air: 'Amber 200', earth: 'Light Green 300',
    notes: {
      fire: 'Glowing coals, the warm centre of the palette.',
      water: 'Pale blue, steam and the clean ring of a kettle.',
      air: 'Amber smoke-light rising from the hearth.',
      earth: 'Fresh green sprig against the dark timber.',
    },
  },
  {
    id: 'graphite', name: 'Graphite', mode: 'dark', blurb: 'Neutral charcoal, cool and clean.',
    bg: 'Grey 900', fire: 'Red 300', water: 'Cyan 300', air: 'Purple 200', earth: 'Lime 300',
    notes: {
      fire: 'Soft coral red, a warm glow in the charcoal.',
      water: 'Cyan, electric but calm.',
      air: 'Orchid lilac, light and drifting.',
      earth: 'Lime-olive, moss on the stone.',
    },
  },
]

export const PALETTES: Palette[] = DEFS.map((d) => ({
  id: d.id,
  name: d.name,
  mode: d.mode,
  blurb: d.blurb,
  bg: swatch(d.bg),
  colors: { fire: swatch(d.fire), water: swatch(d.water), air: swatch(d.air), earth: swatch(d.earth) },
  notes: d.notes,
}))

export function palettesFor(mode: Mode): Palette[] {
  return PALETTES.filter((p) => p.mode === mode)
}

export function ratio(p: Palette, e: Element): number {
  return contrast(p.colors[e].hex, p.bg.hex)
}

export function minRatio(p: Palette): number {
  return Math.min(...ELEMENTS.map((e) => ratio(p, e)))
}

const INKS = ['Grey 900', 'Grey 50', 'Black', 'White'] as const

/** A body-text colour for a BG: the first of a soft near-black/near-white that reaches 7:1, else the best of black and white. */
export function inkOn(bg: string): string {
  for (const n of INKS) {
    const hex = swatch(n).hex
    if (contrast(hex, bg) >= 7) return hex
  }
  return contrast('#000000', bg) >= contrast('#FFFFFF', bg) ? '#000000' : '#FFFFFF'
}
