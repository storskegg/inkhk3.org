import { useRef } from 'react'
import { palettesFor, type Mode } from './palettes'
import { useLabState, type Tab } from './useLabState'
import { Swatches } from './Swatches'
import { Showcase } from './Showcase'

const TABS: { id: Tab; label: string }[] = [
  { id: 'swatches', label: 'Swatches' },
  { id: 'showcase', label: 'Showcase' },
]

export function App() {
  const [state, update] = useLabState()
  const palettes = palettesFor(state.mode)
  const chosen = palettes.find((p) => p.id === state.palette) ?? palettes[0]
  const tabRefs = useRef<Record<Tab, HTMLButtonElement | null>>({ swatches: null, showcase: null })

  const onTabKey = (e: React.KeyboardEvent) => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return
    const next = state.tab === 'swatches' ? 'showcase' : 'swatches'
    update({ tab: next })
    tabRefs.current[next]?.focus()
  }

  return (
    <div className="lab" data-mode={state.mode}>
      <header className="lab-header">
        <h1>Theme lab</h1>
        <div role="tablist" aria-label="View" className="tabs" onKeyDown={onTabKey}>
          {TABS.map((t) => (
            <button
              key={t.id}
              ref={(el) => {
                tabRefs.current[t.id] = el
              }}
              role="tab"
              id={`tab-${t.id}`}
              aria-selected={state.tab === t.id}
              aria-controls={`panel-${t.id}`}
              tabIndex={state.tab === t.id ? 0 : -1}
              onClick={() => update({ tab: t.id })}
            >
              {t.label}
            </button>
          ))}
        </div>
        <div role="group" aria-label="Display mode" className="modes">
          {(['light', 'dark'] as Mode[]).map((m) => (
            <button key={m} aria-pressed={state.mode === m} onClick={() => update({ mode: m })}>
              {m === 'light' ? 'Light' : 'Dark'}
            </button>
          ))}
        </div>
      </header>
      <main>
        <div role="tabpanel" id={`panel-${state.tab}`} aria-labelledby={`tab-${state.tab}`}>
          {state.tab === 'swatches' ? (
            <Swatches palettes={palettes} />
          ) : (
            <Showcase palettes={palettes} chosen={chosen} onPick={(id) => update({ palette: id })} />
          )}
        </div>
      </main>
    </div>
  )
}
