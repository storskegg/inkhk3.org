import { ELEMENTS, inkOn, ratio, type Palette } from './palettes'
import { fmt, grade } from './contrast'

const LABEL: Record<string, string> = { fire: 'Fire', water: 'Water', air: 'Air', earth: 'Earth' }

export function Swatches({ palettes }: { palettes: Palette[] }) {
  return (
    <ul className="grid">
      {palettes.map((p) => {
        const ink = inkOn(p.bg.hex)
        return (
          <li key={p.id} className="pcard" style={{ background: p.bg.hex, color: ink }}>
            <h2>{p.name}</h2>
            <p className="blurb">{p.blurb}</p>
            <p className="bgname">
              BG: {p.bg.name} <code>{p.bg.hex}</code>
            </p>
            <div className="squares">
              {ELEMENTS.map((e) => {
                const r = ratio(p, e)
                return (
                  <div key={e} className="square" style={{ background: p.colors[e].hex, color: p.bg.hex }}>
                    <strong>{LABEL[e]}</strong>
                    <span>{p.colors[e].name}</span>
                    <code>{p.colors[e].hex}</code>
                    <span className="ratio">
                      {fmt(r)}:1 {grade(r)}
                    </span>
                  </div>
                )
              })}
            </div>
            <dl className="notes">
              {ELEMENTS.map((e) => (
                <div key={e}>
                  <dt style={{ color: p.colors[e].hex }}>{LABEL[e]}</dt>
                  <dd>{p.notes[e]}</dd>
                </div>
              ))}
            </dl>
          </li>
        )
      })}
    </ul>
  )
}
