import type { CSSProperties } from 'react'
import { ELEMENTS, inkOn, type Element, type Palette } from './palettes'

const PLANETS: { sym: string; name: string; el: Element }[] = [
  { sym: '☉', name: 'Sun', el: 'fire' },
  { sym: '☽', name: 'Moon', el: 'water' },
  { sym: '♂', name: 'Mars', el: 'fire' },
  { sym: '☿', name: 'Mercury', el: 'air' },
  { sym: '♃', name: 'Jupiter', el: 'air' },
  { sym: '♀', name: 'Venus', el: 'earth' },
  { sym: '♄', name: 'Saturn', el: 'earth' },
]
// The classical (Chaldean) order the hours follow, slowest to fastest.
const HOUR_ORDER = ['♄', '♃', '♂', '☉', '♀', '☿', '☽']
const SYM_EL = Object.fromEntries(PLANETS.map((p) => [p.sym, p.el])) as Record<string, Element>

function Ring() {
  const cx = 110
  const cy = 110
  return (
    <svg viewBox="0 0 220 220" role="img" aria-label="A dial of twelve planetary hours, each planet in its element's colour" className="ring">
      <circle cx={cx} cy={cy} r="104" fill="none" stroke="var(--ink)" strokeWidth="1.5" />
      <circle cx={cx} cy={cy} r="62" fill="none" stroke="var(--ink)" strokeWidth="1" strokeDasharray="2 4" />
      {Array.from({ length: 12 }, (_, i) => {
        const a = (i / 12) * 2 * Math.PI - Math.PI / 2
        const sym = HOUR_ORDER[i % 7]
        const x = cx + 83 * Math.cos(a)
        const y = cy + 83 * Math.sin(a) + 7
        return (
          <text key={i} x={x} y={y} textAnchor="middle" fontSize="22" fill={`var(--${SYM_EL[sym]})`}>
            {sym}
          </text>
        )
      })}
      <g className="hand">
        <line x1={cx} y1={cy} x2={cx} y2={cy - 50} stroke="var(--fire)" strokeWidth="3" strokeLinecap="round" />
      </g>
      <circle cx={cx} cy={cy} r="5" fill="var(--fire)" />
    </svg>
  )
}

function Wheel() {
  // Four quarters, one per element, as arcs of a circle.
  const q: { el: Element; d: string; lx: number; ly: number }[] = [
    { el: 'fire', d: 'M100 100 L100 10 A90 90 0 0 1 190 100 Z', lx: 140, ly: 60 },
    { el: 'water', d: 'M100 100 L190 100 A90 90 0 0 1 100 190 Z', lx: 140, ly: 150 },
    { el: 'earth', d: 'M100 100 L100 190 A90 90 0 0 1 10 100 Z', lx: 60, ly: 150 },
    { el: 'air', d: 'M100 100 L10 100 A90 90 0 0 1 100 10 Z', lx: 60, ly: 60 },
  ]
  return (
    <svg viewBox="0 0 200 200" role="img" aria-label="A wheel of the four elements" className="wheel">
      {q.map((s) => (
        <g key={s.el}>
          <path d={s.d} fill={`var(--${s.el})`} stroke="var(--bg)" strokeWidth="3" />
          <text x={s.lx} y={s.ly + 4} textAnchor="middle" fontSize="13" fontWeight="700" fill="var(--bg)">
            {s.el[0].toUpperCase() + s.el.slice(1)}
          </text>
        </g>
      ))}
      <circle cx="100" cy="100" r="16" fill="var(--bg)" />
      <text x="100" y="107" textAnchor="middle" fontSize="20" fill="var(--ink)">
        ✦
      </text>
    </svg>
  )
}

// The 16 four-line figures: each line is one or two dots; rows read Fire, Air, Water, Earth from the top.
const ROW_EL: Element[] = ['fire', 'air', 'water', 'earth']

function Figures() {
  return (
    <svg viewBox="0 0 280 280" role="img" aria-label="All sixteen four-line dot figures, each row in an element's colour" className="figures">
      {Array.from({ length: 16 }, (_, n) => {
        const gx = (n % 4) * 70 + 10
        const gy = Math.floor(n / 4) * 70 + 8
        return (
          <g key={n}>
            {ROW_EL.map((el, row) => {
              const two = (n >> (3 - row)) & 1
              const y = gy + row * 14 + 6
              return two ? (
                <g key={row} fill={`var(--${el})`}>
                  <circle cx={gx + 18} cy={y} r="4.5" />
                  <circle cx={gx + 34} cy={y} r="4.5" />
                </g>
              ) : (
                <circle key={row} cx={gx + 26} cy={y} r="4.5" fill={`var(--${el})`} />
              )
            })}
          </g>
        )
      })}
    </svg>
  )
}

const CARDS: { el: Element; title: string; body: string; tag: string }[] = [
  { el: 'fire', title: 'Kindling', body: 'A card on the quick, hot things: the spark, the noon, the sudden decision.', tag: 'Hot and dry' },
  { el: 'water', title: 'Tide', body: 'A card on the slow, deep things: memory, rhythm and what rises and falls.', tag: 'Cold and wet' },
  { el: 'air', title: 'Breath', body: 'A card on the light things: messages, weather and the turning of a thought.', tag: 'Hot and wet' },
  { el: 'earth', title: 'Ground', body: 'A card on the heavy things: stone, seed, measure and the keeping of a promise.', tag: 'Cold and dry' },
]

export function Showcase({ palettes, chosen, onPick }: { palettes: Palette[]; chosen: Palette; onPick: (id: string) => void }) {
  const ink = inkOn(chosen.bg.hex)
  const vars = {
    '--bg': chosen.bg.hex,
    '--ink': ink,
    '--fire': chosen.colors.fire.hex,
    '--water': chosen.colors.water.hex,
    '--air': chosen.colors.air.hex,
    '--earth': chosen.colors.earth.hex,
  } as CSSProperties

  return (
    <>
      <div role="group" aria-label="Palette" className="picker">
        {palettes.map((p) => (
          <button key={p.id} aria-pressed={p.id === chosen.id} onClick={() => onPick(p.id)}>
            <span className="dots" aria-hidden="true">
              <i style={{ background: p.bg.hex }} />
              {ELEMENTS.map((e) => (
                <i key={e} style={{ background: p.colors[e].hex }} />
              ))}
            </span>
            {p.name}
          </button>
        ))}
      </div>

      <div className="sample" style={vars}>
        <section className="hero">
          <p className="kicker">☥ A sample page in {chosen.name}</p>
          <h2>The Hours of the Wandering Stars</h2>
          <p>Seven lights cross the sky and take turns at the helm of the day. Read whose hour it is before you begin.</p>
          <button className="cta">Read the hour</button>
        </section>

        <section aria-labelledby="hours-h">
          <h3 id="hours-h">Planetary hours</h3>
          <div className="hours">
            <Ring />
            <ul className="planets">
              {PLANETS.map((p) => (
                <li key={p.name}>
                  <span className="sym" style={{ color: `var(--${p.el})` }} aria-hidden="true">
                    {p.sym}
                  </span>
                  {p.name} <em style={{ color: `var(--${p.el})` }}>{p.el}</em>
                </li>
              ))}
            </ul>
          </div>
        </section>

        <section aria-labelledby="charts-h">
          <h3 id="charts-h">Elements and figures</h3>
          <div className="charts">
            <Wheel />
            <Figures />
          </div>
        </section>

        <section aria-labelledby="cards-h">
          <h3 id="cards-h">Four notes</h3>
          <div className="cards">
            {CARDS.map((c) => (
              <article key={c.el} style={{ borderColor: `var(--${c.el})` }}>
                <h4 style={{ color: `var(--${c.el})` }}>{c.title}</h4>
                <p>{c.body}</p>
                <a href="#/" onClick={(e) => e.preventDefault()} style={{ color: `var(--${c.el})` }}>
                  Read on
                </a>
                <span className="tag" style={{ color: `var(--${c.el})`, borderColor: `var(--${c.el})` }}>
                  {c.tag}
                </span>
              </article>
            ))}
          </div>
        </section>
      </div>
    </>
  )
}
