import { useCallback, useEffect, useState } from 'react'
import type { Mode } from './palettes'

export type Tab = 'swatches' | 'showcase'
export type LabState = { mode: Mode; tab: Tab; palette: string | null }

const KEY = 'theme-lab'
const DEFAULTS: LabState = { mode: 'light', tab: 'swatches', palette: null }

function parse(s: string): Partial<LabState> {
  // "#/dark/showcase/slate" (the palette part is optional)
  const [mode, tab, palette] = s.replace(/^#\/?/, '').split('/')
  const out: Partial<LabState> = {}
  if (mode === 'light' || mode === 'dark') out.mode = mode
  if (tab === 'swatches' || tab === 'showcase') out.tab = tab
  if (palette) out.palette = palette
  return out
}

function load(): LabState {
  let stored: Partial<LabState> = {}
  try {
    stored = JSON.parse(localStorage.getItem(KEY) ?? '{}')
  } catch {
    /* ignore a broken value */
  }
  return { ...DEFAULTS, ...stored, ...parse(location.hash) }
}

/** Mode, tab and chosen palette, kept in the URL hash (and localStorage when the hash is empty). */
export function useLabState(): [LabState, (patch: Partial<LabState>) => void] {
  const [state, setState] = useState<LabState>(load)

  useEffect(() => {
    const hash = `#/${state.mode}/${state.tab}${state.palette ? `/${state.palette}` : ''}`
    if (location.hash !== hash) history.replaceState(null, '', hash)
    try {
      localStorage.setItem(KEY, JSON.stringify(state))
    } catch {
      /* private mode */
    }
  }, [state])

  useEffect(() => {
    const onHash = () => setState((s) => ({ ...s, ...parse(location.hash) }))
    window.addEventListener('hashchange', onHash)
    return () => window.removeEventListener('hashchange', onHash)
  }, [])

  const update = useCallback((patch: Partial<LabState>) => setState((s) => ({ ...s, ...patch })), [])
  return [state, update]
}
