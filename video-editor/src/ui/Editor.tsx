import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';
import { ArrowLeft, ArrowUp, Captions as CaptionsIcon, ChevronLeft, ChevronRight, Film, MessageSquare, Music, Pause, Play, Plus, Redo2, Scissors, Settings2, Shapes, SlidersHorizontal, Trash2, Type, Undo2 } from 'lucide-react';
import { answeredBy, MODELS, saveFile } from '../ai/claude';
import { change } from '../ai/flow';
import { watch } from '../ai/watch';
import { exportVideo, type Result } from '../export/export';
import { applyPlan, duration, maxDur, moveShot, patchItem, removeItem, SIZES, split, uid, type Ratio } from '../project/ops';
import { beatsOf, snapCuts } from '../project/beat';
import { ANIMS, EFFECTS, FONTS, RAMPS, SFX, TEMPLATES, TRANSITIONS, type Layer, type Media, type Project, type Shot, type Sound, type Template } from '../project/types';
import { Player } from '../render/player';
import type { Session } from './App';
import { Choice, clock, Files, Sheet, Slide, Working } from './bits';
import { hear } from '../audio/hear';
import { RECIPES } from '../skills/recipes';
import { useSkills } from '../skills/store';
import { CaptionPanel } from './CaptionPanel';
import { Timeline } from './Timeline';

type Panel = '' | 'media' | 'text' | 'graphic' | 'sound' | 'captions' | 'ask' | 'look' | 'edit' | 'export';
const FIELDS: Record<Template, [string, string, string][]> = {
  phone: [['title', 'Title', 'Meet the app'], ['app', 'App name', 'Firstcut'], ['lines', 'Rows in the app, split by |', 'Plan | Cut | Share'], ['accent', 'App colour', '#0f7a3d'], ['bg', 'Background', '#f1f1ef']],
  title: [['text', 'Words', 'LAST MINUTE'], ['color', 'Colour', ''], ['bg', 'Background', '']],
  score: [['home', 'Home', 'HOME'], ['away', 'Away', 'AWAY'], ['homeScore', 'Home goals', '2'], ['awayScore', 'Away goals', '1'], ['note', 'Note', "90+3'"], ['accent', 'Colour', '#0f7a3d']],
  player: [['name', 'Name', 'PLAYER NAME'], ['detail', 'Detail', 'Forward'], ['number', 'Number', '10'], ['accent', 'Colour', '#0f7a3d']],
  counter: [['from', 'From', '0'], ['to', 'To', '100'], ['suffix', 'After the number', ''], ['label', 'Label', 'goals'], ['color', 'Colour', ''], ['bg', 'Background', '']],
};
const RAMP: Record<Shot['ramp'], string> = { none: 'Steady', 'fast-slow': 'Fast to slow', 'slow-fast': 'Slow to fast', 'fast-slow-fast': 'Slow in the middle' }, EFFECT: Record<Shot['effect'], string> = { none: 'None', pulse: 'Beat pulse', mono: 'Black and white', split: 'Colour split', bars: 'Cinema bars' };
const NAMES: Record<Template, string> = { phone: 'Phone opening', title: 'Big title', score: 'Score bar', player: 'Player card', counter: 'Counter' };
const wide = () => matchMedia('(min-width: 1000px)').matches;

export function Editor({ s }: { s: Session }) {
  const p = s.doc.project, canvas = useRef<HTMLCanvasElement>(null), root = useRef<HTMLDivElement>(null), time = useRef<HTMLSpanElement>(null), [player, setPlayer] = useState<Player | null>(null), [playing, setPlaying] = useState(false), [sel, setSel] = useState(''), [panel, setPanel] = useState<Panel>(() => (p.shots.length || wide() ? '' : 'media')), [notice, setNotice] = useState('');
  const [desktop, setDesktop] = useState(wide), now = useRef(s); now.current = s;
  useEffect(() => { const m = matchMedia('(min-width: 1000px)'), f = () => setDesktop(m.matches); m.addEventListener('change', f); return () => m.removeEventListener('change', f); }, []);
  useEffect(() => {
    const pl = new Player(canvas.current!, now.current.doc.project, (id) => now.current.file(id)), show = (t: number) => { if (time.current) time.current.textContent = clock(t); };
    pl.onTime = (t) => { show(t); root.current?.querySelector('.track-scroll')?.dispatchEvent(new CustomEvent('tick', { detail: t })); }; pl.onState = () => setPlaying(pl.playing); pl.onBroken = (l, why) => setNotice(`${l.name} could not be drawn. ${why}`); setPlayer(pl); return () => pl.destroy();
  }, [p.width, p.height]);
  useEffect(() => { player?.set(p); }, [player, p]);
  const set = s.setProject, shot = p.shots.find((x) => x.id === sel), layer = p.layers.find((x) => x.id === sel), sound = p.sounds.find((x) => x.id === sel), t = () => player?.t ?? 0, total = duration(p);
  const patch = (o: object, label = '') => set(patchItem(p, sel, o), label && `${label}-${sel}`), remove = () => { set(removeItem(p, sel)); setSel(''); setPanel(''); }, cut = () => { const n = split(p, t()); if (n === p) setNotice('Move the playhead further from the edge of the shot to split it'); else { setNotice(''); set(n); } };
  const toggle = useCallback(() => { if (player) { if (player.playing) player.pause(); else void player.play(); } }, [player]);
  useEffect(() => { const key = (e: KeyboardEvent) => { if ((e.target as HTMLElement).closest('input, textarea, select')) return; const mod = e.metaKey || e.ctrlKey; if (e.code === 'Space' && !(e.target as HTMLElement).closest('button, a, label')) { e.preventDefault(); toggle(); } else if (mod && e.key.toLowerCase() === 'z') { e.preventDefault(); (e.shiftKey ? now.current.redo : now.current.undo)?.(); } else if ((e.key === 'Delete' || e.key === 'Backspace') && sel) { e.preventDefault(); remove(); } else if (e.key.toLowerCase() === 's' && !mod) cut(); }; addEventListener('keydown', key); return () => removeEventListener('keydown', key); });
  const pick = (id: string) => { setSel(id); setNotice(''); if (id && panel && panel !== 'edit') setPanel(''); if (!id && panel === 'edit') setPanel(''); };
  const add = (o: { shots?: object[]; layers?: object[]; sounds?: object[] }, id: string) => { set(applyPlan(p, { shots: [...p.shots, ...(o.shots ?? [])], layers: [...p.layers, ...(o.layers ?? [])], sounds: [...p.sounds, ...(o.sounds ?? [])] })); setSel(id); setPanel(desktop ? 'edit' : ''); setNotice(''); };
  const needShots = () => { if (total) return false; setNotice('Add a clip or a graphic with a background first'); return true; };
  const addMedia = (m: Media) => { const id = uid(); if (m.kind === 'audio') { if (!needShots()) add({ sounds: [{ id, mediaId: m.id, start: 0, in: 0, dur: m.duration, role: 'music' }] }, id); return; } add({ shots: [{ id, mediaId: m.id, dur: m.kind === 'image' ? 3 : m.duration, volume: p.sounds.length ? 0 : 1 }] }, id); };
  const addLayer = (l: object) => { const id = uid(), empty = !total, start = empty ? 0 : Math.max(0, Math.min(t(), total - 0.5)); add({ shots: empty ? [{ dur: 5, bg: '#f1f1ef' }] : [], layers: [{ ...l, id, start }] }, id); setTimeout(() => player?.seek(start + 0.9), 0); };

  const bodies: Record<Exclude<Panel, ''>, () => [string, ReactNode]> = {
    media: () => ['Media', <MediaPanel key="m" s={s} onAdd={addMedia} />],
    text: () => ['Text', <><p className="lead">The text starts at the playhead.</p><button className="button wide" onClick={() => addLayer({ kind: 'text', text: 'Your text', dur: 2, font: 'Anton', size: 0.13, y: 0.5, anim: 'pop', color: total ? '#ffffff' : '#111111' })}><Plus />Add text</button></>],
    graphic: () => ['Graphics', <><div className="grid">{TEMPLATES.map((k) => <button key={k} onClick={() => addLayer({ kind: 'motion', name: NAMES[k], template: k, dur: k === 'phone' ? 5 : 3, params: Object.fromEntries(FIELDS[k].map(([f, , v]) => [f, v])) })}>{NAMES[k]}</button>)}</div><p className="lead">For anything else, ask Claude and it will draw it in code.</p><button className="button quiet wide" onClick={() => setPanel(desktop ? '' : 'ask')}><MessageSquare />Ask Claude</button></>],
    sound: () => ['Sound', <><h3>Effects</h3><div className="grid">{SFX.map((k) => <button key={k} onClick={() => { if (needShots()) return; const id = uid(); add({ sounds: [{ id, sfx: k, start: Math.min(t(), total - 0.1), volume: 0.6 }] }, id); }}>{k.replace('-', ' ')}</button>)}</div>{p.shots.length > 1 && beatsOf(p).length > 3 && <><h3>Beat</h3><button className="button quiet wide" onClick={() => { const r = snapCuts(p); if (r.moved) set(r.project); setNotice(r.moved ? `${r.moved} ${r.moved === 1 ? 'cut' : 'cuts'} moved onto the beat` : 'Every cut near a beat is already on it'); }}><Music />Snap cuts to the beat</button></>}<h3>Music and voice</h3><MediaPanel s={s} onAdd={addMedia} only="audio" /></>],
    captions: () => ['Captions', <CaptionPanel key="c" s={s} seek={(n) => player?.seek(n)} />],
    ask: () => ['Ask Claude', <Ask key="a" s={s} at={t} onDone={() => setSel('')} />],
    look: () => ['Look', <Look key="l" p={p} set={set} />],
    edit: () => ['Edit', shot ? <ShotEdit x={shot} p={p} patch={patch} move={(n) => set(moveShot(p, sel, n))} /> : layer ? <LayerEdit x={layer} patch={patch} /> : sound ? <SoundEdit x={sound} patch={patch} /> : <p className="lead">Choose something on the timeline to change it.</p>],
    export: () => ['Export', <Export key="e" s={s} stop={() => player?.pause()} />],
  };
  const shown = panel ? bodies[panel]() : desktop && sel ? bodies.edit() : null, tool = (k: Panel, icon: ReactNode, name: string) => <button key={name} aria-pressed={panel === k} onClick={() => setPanel(panel === k ? '' : k)}>{icon}<span>{name}</span></button>, act = (icon: ReactNode, name: string, on: () => void, off = false) => <button key={name} onClick={on} disabled={off}>{icon}<span>{name}</span></button>, i = p.shots.findIndex((x) => x.id === sel);
  return <div className="editor" ref={root}>
    <header className="bar"><button className="icon" aria-label="All projects" onClick={s.close}><ArrowLeft /></button><input className="name" aria-label="Project name" value={p.name} maxLength={48} onChange={(e) => set({ ...p, name: e.target.value }, 'name')} /><button className="icon" aria-label="Undo" disabled={!s.undo} onClick={s.undo}><Undo2 /></button><button className="icon" aria-label="Redo" disabled={!s.redo} onClick={s.redo}><Redo2 /></button><button className="button" disabled={!total} onClick={() => { player?.pause(); setPanel('export'); }}>Export</button></header>
    {desktop && <aside className="left"><h2>Ask Claude</h2><Ask s={s} at={t} onDone={() => setSel('')} /></aside>}
    <div className="stage"><canvas ref={canvas} width={p.width > p.height ? 960 : 540} height={Math.round((p.width > p.height ? 960 : 540) * (p.height / p.width))} style={{ aspectRatio: `${p.width} / ${p.height}` }} aria-label="Video preview" onClick={toggle} />{!total && <div className="empty"><p>Nothing on the timeline yet</p><button className="button" onClick={() => setPanel('media')}><Plus />Add media</button></div>}</div>
    {(notice || s.saveError) && <p className="notice" role="status">{notice || s.saveError}<button onClick={() => setNotice('')}>Dismiss</button></p>}
    <div className="transport"><span ref={time}>{clock(t())}</span><button className="icon play" aria-label={playing ? 'Pause' : 'Play'} disabled={!total} onClick={toggle}>{playing ? <Pause /> : <Play />}</button><span>{clock(total)}</span></div>
    <Timeline p={p} player={player} file={s.file} selected={sel} onSelect={pick} onChange={set} />
    <nav className="tools" aria-label="Tools">{sel && !desktop ? <>
      {act(<ChevronLeft />, 'Back', () => pick(''))}{act(<SlidersHorizontal />, 'Edit', () => setPanel(panel === 'edit' ? '' : 'edit'))}{shot && <>{act(<Scissors />, 'Split', cut)}{act(<ChevronLeft />, 'Earlier', () => set(moveShot(p, sel, -1)), i <= 0)}{act(<ChevronRight />, 'Later', () => set(moveShot(p, sel, 1)), i >= p.shots.length - 1)}</>}{act(<Trash2 />, 'Delete', remove)}
    </> : <>{!desktop && tool('ask', <MessageSquare />, 'Ask')}{tool('media', <Film />, 'Media')}{tool('text', <Type />, 'Text')}{tool('graphic', <Shapes />, 'Graphics')}{tool('sound', <Music />, 'Sound')}{tool('captions', <CaptionsIcon />, 'Captions')}{desktop && act(<Scissors />, 'Split', cut, !p.shots.length)}{tool('look', <Settings2 />, 'Look')}{desktop && act(<Trash2 />, 'Delete', remove, !sel)}</>}</nav>
    {shown ? <Sheet key={panel || 'edit'} title={shown[0]} onClose={() => { if (panel === 'edit' || !panel) setSel(''); setPanel(''); }}>{shown[1]}</Sheet> : desktop && <section className="sheet idle"><p className="lead">Choose something on the timeline to change it, or add something new from the tools.</p></section>}
  </div>;
}
function MediaPanel({ s, onAdd, only }: { s: Session; onAdd: (m: Media) => void; only?: 'audio' }) {
  const [busy, setBusy] = useState(false), [errors, setErrors] = useState<string[]>([]), list = s.doc.project.media.filter((m) => !only || m.kind === only);
  return <><Files className="button wide" accept={only ? 'audio/*' : undefined} onFiles={async (f) => { setBusy(true); const r = await s.addFiles(f); setErrors(r.errors); setBusy(false); }}><Plus />{busy ? 'Reading files' : 'Add files'}</Files>{errors.map((e) => <p className="error" role="alert" key={e}>{e}</p>)}
    <ul className="rows">{list.map((m) => <li key={m.id}><div><b className="cut">{m.name}</b><span>{m.kind === 'image' ? 'Photo' : clock(m.duration)}{m.bpm ? `, ${m.bpm} bpm` : ''}</span></div><button className="button quiet" aria-label={`Add ${m.name}`} onClick={() => onAdd(m)}>Add</button></li>)}</ul></>;
}
type Patch = (o: object, label?: string) => void;
export const Colour = ({ label, value, onChange }: { label: string; value: string; onChange: (v: string) => void }) => <label className="colour"><span>{label}</span><input type="color" value={/^#[0-9a-f]{6}$/i.test(value) ? value : '#ffffff'} onChange={(e) => onChange(e.target.value)} /></label>;
function ShotEdit({ x, p, patch, move }: { x: Shot; p: Project; patch: Patch; move: (n: number) => void }) {
  const m = p.media.find((k) => k.id === x.mediaId), i = p.shots.indexOf(x);
  return <><h3 className="cut">{m?.name ?? 'Background'}</h3><div className="only-wide pair"><button className="button quiet" disabled={!i} onClick={() => move(-1)}>Earlier</button><button className="button quiet" disabled={i === p.shots.length - 1} onClick={() => move(1)}>Later</button></div>
    <Slide label="Length" value={x.dur} min={0.1} max={Math.min(maxDur(x, p.media), Math.max(10, x.dur))} step={0.05} show={(v) => `${v.toFixed(2)} s`} onChange={(dur) => patch({ dur }, 'dur')} />
    {m ? <>{m.kind === 'video' && <Slide label="Speed" value={x.speed} min={0.2} max={4} step={0.05} show={(v) => `${v.toFixed(2)}x`} onChange={(speed) => patch({ speed, dur: (x.dur * x.speed) / speed }, 'speed')} />}{m.kind === 'video' && <><h3>Speed ramp</h3><Choice label="Speed ramp" value={x.ramp ?? 'none'} options={RAMPS.map((v) => ({ value: v, name: RAMP[v] }))} onChange={(ramp) => patch({ ramp })} /></>}{m.hasAudio && <Slide label="Clip volume" value={x.volume} min={0} max={2} onChange={(volume) => patch({ volume }, 'vol')} />}
      <Slide label="Zoom at start" value={x.zoomFrom} min={1} max={3} onChange={(zoomFrom) => patch({ zoomFrom }, 'zf')} /><Slide label="Zoom at end" value={x.zoomTo} min={1} max={3} onChange={(zoomTo) => patch({ zoomTo }, 'zt')} /><Slide label="Left to right" value={x.focusX} min={0} max={1} onChange={(focusX) => patch({ focusX }, 'fx')} /><Slide label="Top to bottom" value={x.focusY} min={0} max={1} onChange={(focusY) => patch({ focusY }, 'fy')} /><Slide label="Shake" value={x.shake} min={0} max={1} onChange={(shake) => patch({ shake }, 'sh')} /><h3>Effect</h3><Choice label="Effect" value={x.effect ?? 'none'} options={EFFECTS.map((v) => ({ value: v, name: EFFECT[v] }))} onChange={(effect) => patch({ effect })} />{x.effect === 'pulse' && !beatsOf(p).length && <p className="lead">Add music with a beat and the picture jumps with it.</p>}</> : <Colour label="Colour" value={x.bg} onChange={(bg) => patch({ bg }, 'bg')} />}
    {i > 0 && <><h3>Transition in</h3><Choice label="Transition in" value={x.transition} options={TRANSITIONS} onChange={(transition) => patch({ transition })} /></>}</>;
}
function LayerEdit({ x, patch }: { x: Layer; patch: Patch }) {
  const time = <><Slide label="Length" value={x.dur} min={0.1} max={Math.max(10, x.dur)} step={0.05} show={(v) => `${v.toFixed(2)} s`} onChange={(dur) => patch({ dur }, 'dur')} /></>;
  if (x.kind === 'motion') return <><h3>{x.name}</h3>{time}{x.template && !x.code ? FIELDS[x.template].map(([k, name]) => (/Colour|Background|colour/.test(name) ? <Colour key={k} label={name} value={x.params[k] ?? ''} onChange={(v) => patch({ params: { ...x.params, [k]: v } }, k)} /> : <label key={k} className="field"><span>{name}</span><input value={x.params[k] ?? ''} onChange={(e) => patch({ params: { ...x.params, [k]: e.target.value } }, k)} /></label>)) : <p className="lead">Claude drew this in code. Ask Claude to change its words, colours or movement.</p>}</>;
  return <TextEdit x={x} patch={patch}>{time}</TextEdit>;
}
function TextEdit({ x, patch, children }: { x: Extract<Layer, { kind: 'text' }>; patch: Patch; children: ReactNode }) {
  // Kept here so the box can be empty while typing. The layer itself always has some text.
  const [text, setText] = useState(x.text); useEffect(() => setText(x.text), [x.id]); // eslint-disable-line
  return <><label className="field"><span>Text</span><textarea rows={2} value={text} onChange={(e) => { setText(e.target.value); if (e.target.value.trim()) patch({ text: e.target.value }, 'text'); }} /></label>
    <div className="choice fonts" role="group" aria-label="Font">{FONTS.map((f) => <button key={f} aria-pressed={f === x.font} style={{ fontFamily: `"${f}"` }} onClick={() => patch({ font: f })}>{f}</button>)}</div>
    <Slide label="Size" value={x.size} min={0.03} max={0.4} step={0.005} onChange={(size) => patch({ size }, 'size')} /><Slide label="Left to right" value={x.x} min={0} max={1} onChange={(v) => patch({ x: v }, 'x')} /><Slide label="Top to bottom" value={x.y} min={0} max={1} onChange={(v) => patch({ y: v }, 'y')} />
    <Colour label="Colour" value={x.color} onChange={(color) => patch({ color }, 'color')} /><label className="colour"><span>Outline</span><input type="checkbox" checked={!!x.outline} onChange={(e) => patch({ outline: e.target.checked ? '#111111' : null })} /></label>{x.outline && <Colour label="Outline colour" value={x.outline} onChange={(outline) => patch({ outline }, 'outline')} />}
    <h3>Animation</h3><Choice label="Animation" value={x.anim} options={ANIMS} onChange={(anim) => patch({ anim })} />{children}</>;
}
function SoundEdit({ x, patch }: { x: Sound; patch: Patch }) {
  return <><Slide label="Volume" value={x.volume} min={0} max={2} onChange={(volume) => patch({ volume }, 'vol')} />{x.mediaId && <><h3>Used as</h3><Choice label="Used as" value={x.role} options={['music', 'voice'] as const} onChange={(role) => patch({ role })} /><p className="lead">Music gets quieter while a voice is speaking.</p></>}</>;
}
function Look({ p, set }: { p: Project; set: Session['setProject'] }) {
  const g = p.grade, grade = (o: object, k: string) => set({ ...p, grade: { ...g, ...o } }, `grade-${k}`), ratio = (Object.keys(SIZES) as Ratio[]).find((k) => SIZES[k][0] === p.width && SIZES[k][1] === p.height) ?? '9:16';
  return <><h3>Format</h3><Choice label="Format" value={ratio} options={Object.keys(SIZES) as Ratio[]} onChange={(r) => set({ ...p, width: SIZES[r][0], height: SIZES[r][1] })} /><h3>Colour</h3><Slide label="Contrast" value={g.contrast} min={0.5} max={2} onChange={(contrast) => grade({ contrast }, 'c')} /><Slide label="Saturation" value={g.saturation} min={0} max={2} onChange={(saturation) => grade({ saturation }, 's')} /><Slide label="Brightness" value={g.brightness} min={0.5} max={1.5} onChange={(brightness) => grade({ brightness }, 'b')} /></>;
}
function Ask({ s, at, onDone }: { s: Session; at: () => number; onDone: () => void }) {
  const { list: skills } = useSkills(), { flow } = s.doc, [text, setText] = useState(''), [busy, setBusy] = useState(''), [error, setError] = useState(''), ctl = useRef<AbortController | null>(null), end = useRef<HTMLDivElement>(null), now = useRef(s); now.current = s;
  useEffect(() => () => ctl.current?.abort(), []); useEffect(() => { end.current?.scrollIntoView({ block: 'nearest' }); }, [flow.chat.length, busy]);
  const send = async () => {
    const q = text.trim(); if (!q || busy) return; const c = (ctl.current = new AbortController()), note = (n: string) => { if (!c.signal.aborted) setBusy(n); }; let before = s.doc.project; setText(''); setError(''); setBusy('Starting'); s.setFlow({ chat: [...flow.chat, { who: 'you', text: q }] });
    try { before = await hear(before, s.file, s.learn, { signal: c.signal, note }); before = await watch(before, s.file, s.learn, flow.model, { signal: c.signal, note }); const r = await change(before, flow, q, at(), s.file, { signal: c.signal, note }); if (c.signal.aborted) return; const d = now.current.doc; if (d.project !== before) throw new Error('You changed the timeline while Claude was working, so its version was not applied. Ask again'); now.current.setProject(r.project); now.current.setFlow({ chat: [...d.flow.chat, { who: 'claude', text: r.reply }] }); onDone(); } catch (e) { if (!c.signal.aborted) { setError((e as Error).message); setText(q); } } finally { if (ctl.current === c) setBusy(''); }
  };
  return <div className="ask"><div className="chat">{!flow.chat.length && <p className="lead">Say what to change. For example: make the intro faster, or add a score bar when the goal goes in.</p>}{flow.chat.map((m, k) => <p key={k} className={m.who}>{m.text}</p>)}{busy && <Working text={busy} onStop={() => { ctl.current?.abort(); setBusy(''); }} />}{error && <p className="error" role="alert">{error}</p>}<div ref={end} /></div>
    <form onSubmit={(e) => { e.preventDefault(); void send(); }}><textarea rows={2} aria-label="What to change" placeholder="What should change?" value={text} onChange={(e) => setText(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey && desktopKeys()) { e.preventDefault(); void send(); } }} /><button className="icon solid" aria-label="Send" disabled={!text.trim() || !!busy}><ArrowUp /></button></form>
    {<label className="field"><span>Edit style</span><select value={flow.skill?.id ?? ''} onChange={(e) => s.setFlow({ skill: [...skills, ...RECIPES].find((x) => x.id === e.target.value) ?? null })}><option value="">None</option>{flow.skill && ![...skills, ...RECIPES].some((x) => x.id === flow.skill!.id) && <option value={flow.skill.id}>{flow.skill.name}</option>}{!!skills.length && <optgroup label="Your edit skills">{skills.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</optgroup>}<optgroup label="Edit recipes">{RECIPES.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</optgroup></select></label>}
    <Choice label="Model" value={flow.model} options={MODELS.map((m) => ({ value: m.id, name: m.name }))} onChange={(model) => s.setFlow({ model })} />{answeredBy() && !MODELS.some((m) => m.id === flow.model && m.name === answeredBy()) && <small>The last answer came from {answeredBy()}</small>}</div>;
}
const desktopKeys = () => matchMedia('(hover: hover) and (pointer: fine)').matches;
function Export({ s, stop }: { s: Session; stop: () => void }) {
  const p = s.doc.project, [size, setSize] = useState<'1080p' | '720p'>('1080p'), [prog, setProg] = useState<{ done: number; left: number | null } | null>(null), [res, setRes] = useState<(Result & { url: string }) | null>(null), [error, setError] = useState(''), [said, setSaid] = useState(''), ctl = useRef<AbortController | null>(null);
  useEffect(() => () => ctl.current?.abort(), []); useEffect(() => () => { if (res) URL.revokeObjectURL(res.url); }, [res]);
  const go = async () => { stop(); const c = (ctl.current = new AbortController()); setError(''); setRes(null); setProg({ done: 0, left: null }); let lock: WakeLockSentinel | undefined; try { lock = await navigator.wakeLock?.request('screen'); } catch { /* not allowed here */ }
    try { const r = await exportVideo(p, s.file, { scale: size === '1080p' ? 1 : 2 / 3, signal: c.signal, onProgress: (done, left) => setProg({ done, left }) }); setRes({ ...r, url: URL.createObjectURL(r.blob) }); } catch (e) { if (!c.signal.aborted) setError((e as Error).message || 'The export stopped'); } finally { void lock?.release().catch(() => undefined); setProg(null); } };
  if (prog) return <div className="exporting" role="status"><b>{Math.round(prog.done * 100)}%</b><progress value={prog.done} /><p className="lead">{prog.left === null ? 'Preparing' : `About ${prog.left > 90 ? `${Math.round(prog.left / 60)} minutes` : `${Math.max(1, Math.round(prog.left))} seconds`} left`}. Keep this screen open.</p><button className="button quiet wide" onClick={() => ctl.current?.abort()}>Cancel</button></div>;
  if (res) return <><video src={res.url} controls playsInline /><button className="button wide" onClick={async () => { setError(''); try { await saveFile(`${p.name.replace(/[^\p{L}\p{N} _-]/gu, '').trim() || 'video'}.${res.ext}`, res.blob); setSaid('Saved to your downloads'); } catch (e) { setError((e as Error).message); } }}>Save video</button><p className="lead">{said || `${(res.blob.size / 1e6).toFixed(1)} MB, ${res.ext.toUpperCase()}`}</p>{res.skipped.length > 0 && <p className="error">Missing from this video: {res.skipped.join(', ')}</p>}{error && <p className="error" role="alert">{error}</p>}<button className="button quiet wide" onClick={() => setRes(null)}>Export again</button></>;
  return <><h3>Size</h3><Choice label="Size" value={size} options={['1080p', '720p'] as const} onChange={setSize} /><p className="lead">{size === '1080p' ? 'Full quality' : 'About twice as fast, smaller file'}, {p.fps} frames a second</p>{error && <p className="error" role="alert">{error}</p>}<button className="button wide" onClick={go}>Export video</button></>;
}
