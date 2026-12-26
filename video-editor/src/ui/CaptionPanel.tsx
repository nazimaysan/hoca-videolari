import { useEffect, useRef, useState } from 'react';
import { Captions as Icon } from 'lucide-react';
import { fixSpelling } from '../ai/flow';
import { heard, LOOKS, pagesOf, retype, type Page } from '../captions/captions';
import { transcribe } from '../captions/transcribe';
import { cleanCaptions } from '../project/ops';
import { FONTS, type Captions } from '../project/types';
import type { Session } from './App';
import { Choice, clock, Slide } from './bits';
import { Colour } from './Editor';

export function CaptionPanel({ s, seek }: { s: Session; seek: (t: number) => void }) {
  const p = s.doc.project, c = p.captions ?? null, h = heard(p), all = [...h.speech, ...h.music], done = all.filter((id) => p.media.find((m) => m.id === id)?.words);
  const [lang, setLang] = useState<'tr' | 'en'>(() => p.media.find((m) => m.lang)?.lang ?? (navigator.language.startsWith('tr') ? 'tr' : 'en')), [model, setModel] = useState<'fast' | 'accurate' | null>(null), [off, setOff] = useState<string[]>(h.speech.length ? h.music : []), [busy, setBusy] = useState<{ text: string; done: number | null } | null>(null), [error, setError] = useState(''), [redo, setRedo] = useState(false), ctl = useRef<AbortController | null>(null), now = useRef(s); now.current = s;
  // The accurate model needs about 1.5 GB of memory, which is too much to assume on a phone.
  const quality = model ?? (lang === 'tr' && ((navigator as { deviceMemory?: number }).deviceMemory ?? 4) > 4 ? 'accurate' : 'fast');
  useEffect(() => () => ctl.current?.abort(), []);
  const job = async (text: string, fn: (signal: AbortSignal) => Promise<void>) => {
    const k = (ctl.current = new AbortController()); setError(''); setBusy({ text, done: null }); let lock: WakeLockSentinel | undefined; try { lock = await navigator.wakeLock?.request('screen'); } catch { /* not allowed here */ }
    try { await fn(k.signal); } catch (e) { if (!k.signal.aborted) setError((e as Error).message); } finally { void lock?.release().catch(() => undefined); setBusy(null); }
  };
  const use = all.filter((id) => !off.includes(id));
  const listen = () => job('Starting', async (signal) => {
    const files = use.flatMap((id) => { const file = s.file(id), m = p.media.find((x) => x.id === id); return file && m ? [{ id, file, duration: m.duration }] : []; }), got = await transcribe(files, lang, quality, signal, (text, d) => { if (!signal.aborted) setBusy({ text, done: d }); });
    if (![...got.values()].some((w) => w.length)) throw new Error('No speech was found. Check the language and that the clip has a clear voice');
    const q = now.current.doc.project; now.current.setProject({ ...q, media: q.media.map((m) => (got.has(m.id) ? { ...m, words: got.get(m.id), lang } : m)), captions: q.captions ?? cleanCaptions(LOOKS[0].style) }); setRedo(false);
  });
  const spelling = () => job('Checking spelling', async (signal) => { const before = now.current.doc.project, media = await fixSpelling(before, s.doc.flow, { signal }); if (signal.aborted) return; const q = now.current.doc.project; if (q.media !== before.media) throw new Error('The words changed while Claude was checking them. Try again'); now.current.setProject({ ...q, media }); });
  if (busy) return <div className="exporting" role="status"><b>{busy.done === null ? busy.text : `${Math.round(busy.done * 100)}%`}</b><progress value={busy.done ?? undefined} /><p className="lead">{busy.done === null ? '' : `${busy.text}. `}Keep this screen open.</p><button className="button quiet wide" onClick={() => ctl.current?.abort()}>Stop</button></div>;
  if (!c || !done.length || redo) return <>
    {error && <p className="error" role="alert">{error}</p>}
    {!all.length ? <p className="lead">There is nothing to listen to yet. Add a clip or a voice recording, and turn up Clip volume if it is at 0%.</p> : <><h3>Spoken language</h3><Choice label="Spoken language" value={lang} options={[{ value: 'tr', name: 'Turkish' }, { value: 'en', name: 'English' }]} onChange={setLang} />
      <h3>Quality</h3><Choice label="Quality" value={quality} options={[{ value: 'accurate', name: 'Accurate, 241 MB' }, { value: 'fast', name: 'Fast, 76 MB' }]} onChange={setModel} />
      <h3>Listen to</h3><div className="choice">{all.map((id) => <button key={id} aria-pressed={!off.includes(id)} onClick={() => setOff((o) => (o.includes(id) ? o.filter((x) => x !== id) : [...o, id]))}>{p.media.find((m) => m.id === id)?.name}</button>)}</div>
      <p className="lead gap">This runs on your device, so nothing is uploaded. The first time also loads the speech model. Accurate hears Turkish much better, but it is slower and needs a phone with free memory.</p><button className="button wide" disabled={!use.length} onClick={listen}><Icon />Make captions</button></>}
    {redo && <button className="button quiet wide" onClick={() => setRedo(false)}>Cancel</button>}</>;
  const set = (o: Partial<Captions>, k = '') => s.setProject({ ...p, captions: cleanCaptions({ ...c, ...o }) }, k && `cap-${k}`), pages = pagesOf(p);
  return <>{error && <p className="error" role="alert">{error}</p>}
    <label className="colour"><span>Show captions</span><input type="checkbox" checked={c.show} onChange={(e) => set({ show: e.target.checked })} /></label>
    <h3>Style</h3><div className="choice">{LOOKS.map((l) => <button key={l.name} aria-pressed={Object.entries(l.style).every(([k, v]) => c[k as keyof Captions] === v)} style={{ fontFamily: `"${l.style.font}"` }} onClick={() => set(l.style)}>{l.name}</button>)}</div>
    <h3>Words</h3><p className="lead">Tap a line to fix it. Clear it to remove it.</p><button className="button quiet wide" onClick={spelling}>Check spelling with Claude</button>
    <ul className="lines">{pages.map((g) => <Line key={`${g.words[0].media}-${g.words[0].i}-${g.start.toFixed(2)}`} page={g} onFocus={() => seek(g.start + 0.15)} onSave={(t) => s.setProject(retype(p, g, t))} />)}</ul>
    <h3>Font</h3><div className="choice fonts" role="group" aria-label="Font">{FONTS.map((f) => <button key={f} aria-pressed={f === c.font} style={{ fontFamily: `"${f}"` }} onClick={() => set({ font: f })}>{f}</button>)}</div>
    <Slide label="Size" value={c.size} min={0.03} max={0.25} step={0.005} onChange={(size) => set({ size }, 'size')} /><Slide label="Top to bottom" value={c.y} min={0} max={1} onChange={(y) => set({ y }, 'y')} /><Slide label="Words at a time" value={c.words} min={1} max={8} step={1} show={String} onChange={(words) => set({ words }, 'n')} />
    <Colour label="Colour" value={c.color} onChange={(color) => set({ color }, 'c')} /><Colour label="Word being spoken" value={c.active} onChange={(active) => set({ active }, 'a')} />
    <label className="colour"><span>Outline</span><input type="checkbox" checked={!!c.outline} onChange={(e) => set({ outline: e.target.checked ? '#111111' : null })} /></label>{c.outline && <Colour label="Outline colour" value={c.outline} onChange={(outline) => set({ outline }, 'o')} />}
    <label className="colour"><span>Box behind</span><input type="checkbox" checked={!!c.box} onChange={(e) => set({ box: e.target.checked ? '#111111' : null })} /></label>{c.box && <Colour label="Box colour" value={c.box} onChange={(box) => set({ box }, 'b')} />}
    <label className="colour"><span>All capitals</span><input type="checkbox" checked={c.upper} onChange={(e) => set({ upper: e.target.checked })} /></label><label className="colour"><span>Pop in</span><input type="checkbox" checked={c.pop} onChange={(e) => set({ pop: e.target.checked })} /></label>
    <button className="button quiet wide" onClick={() => setRedo(true)}>Make captions again</button></>;
}
function Line({ page, onFocus, onSave }: { page: Page; onFocus: () => void; onSave: (t: string) => void }) {
  const say = page.words.map((w) => w.text).join(' '), [v, setV] = useState(say); useEffect(() => setV(say), [say]);
  return <li><span>{clock(page.start)}</span><input aria-label={`Caption at ${clock(page.start)}`} value={v} onFocus={onFocus} onChange={(e) => setV(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') e.currentTarget.blur(); }} onBlur={() => { if (v.trim() !== say) onSave(v); }} /></li>;
}
