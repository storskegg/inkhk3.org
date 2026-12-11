// WCAG 2.x relative luminance and contrast ratio.
function channel(v: number): number {
  const c = v / 255
  return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4
}

export function luminance(hex: string): number {
  const n = parseInt(hex.slice(1), 16)
  return 0.2126 * channel((n >> 16) & 255) + 0.7152 * channel((n >> 8) & 255) + 0.0722 * channel(n & 255)
}

export function contrast(a: string, b: string): number {
  const la = luminance(a)
  const lb = luminance(b)
  return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
}

/** "AAA" from 7, "AA" from 4.5. Below that the palette is rejected by the tests. */
export function grade(ratio: number): string {
  return ratio >= 7 ? 'AAA' : ratio >= 4.5 ? 'AA' : 'fail'
}

/** Round down to one decimal, so "4.5" is never shown for 4.46. */
export function fmt(ratio: number): string {
  return (Math.floor(ratio * 10) / 10).toFixed(1)
}
