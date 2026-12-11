import { describe, expect, it } from 'vitest'
import { MATERIAL, nameOfHex } from './material'
import { contrast } from './contrast'
import { ELEMENTS, PALETTES, palettesFor, ratio } from './palettes'

describe('Material table', () => {
  it('has 19 families plus black and white, with unique names and hexes', () => {
    // 16 colour families x 14 + Brown, Grey, Blue Grey x 10 + Black + White
    expect(MATERIAL.length).toBe(16 * 14 + 3 * 10 + 2)
    expect(new Set(MATERIAL.map((s) => s.name)).size).toBe(MATERIAL.length)
    expect(new Set(MATERIAL.map((s) => s.hex)).size).toBe(MATERIAL.length)
  })
  it('spot-checks official values', () => {
    const find = (n: string) => MATERIAL.find((s) => s.name === n)?.hex
    expect(find('Red 500')).toBe('#F44336')
    expect(find('Deep Orange 700')).toBe('#E64A19')
    expect(find('Blue Grey 900')).toBe('#263238')
    expect(find('Amber A700')).toBe('#FFAB00')
    expect(find('Black')).toBe('#000000')
  })
})

describe('contrast maths', () => {
  it('matches the WCAG reference ratios', () => {
    expect(contrast('#000000', '#FFFFFF')).toBeCloseTo(21, 5)
    expect(contrast('#777777', '#FFFFFF')).toBeCloseTo(4.48, 2)
  })
})

describe('palettes', () => {
  it('has at least 5 palettes per set, with unique ids', () => {
    expect(palettesFor('light').length).toBeGreaterThanOrEqual(5)
    expect(palettesFor('dark').length).toBeGreaterThanOrEqual(5)
    expect(new Set(PALETTES.map((p) => p.id)).size).toBe(PALETTES.length)
  })

  for (const p of PALETTES) {
    describe(`${p.mode}/${p.name}`, () => {
      const all = [p.bg, ...ELEMENTS.map((e) => p.colors[e])]

      it('uses only real Material colours whose name matches the hex', () => {
        for (const c of all) {
          expect(MATERIAL).toContainEqual({ name: c.name, hex: c.hex })
          expect(nameOfHex(c.hex)).toBe(c.name)
        }
      })

      it('has four distinct element colours', () => {
        expect(new Set(ELEMENTS.map((e) => p.colors[e].hex)).size).toBe(4)
      })

      it('has a note for every element', () => {
        for (const e of ELEMENTS) expect(p.notes[e].length).toBeGreaterThan(10)
      })

      for (const e of ELEMENTS) {
        it(`${e} reaches 4.5:1 against the BG`, () => {
          expect(ratio(p, e)).toBeGreaterThanOrEqual(4.5)
        })
      }

      it('is a light-on-dark or dark-on-light set matching its mode', () => {
        const dark = contrast(p.bg.hex, '#000000') < contrast(p.bg.hex, '#FFFFFF')
        expect(dark).toBe(p.mode === 'dark')
      })
    })
  }
})
