import { useEffect, useRef, useState } from 'react';
import { ArrowLeft, Film, PenLine } from 'lucide-react';
import { MODELS, type ModelId } from '../ai/claude';
import { uid } from '../project/ops';
import { learn } from '../skills/learn';
import { deleteSkill, saveSkill, useSkills, type Skill } from '../skills/store';
import { Choice, Files, Working } from './bits';

export function SkillPage({ skill, onClose }: { skill: Skill | null; onClose: () => void }) {
  const [s, setS] = useState<Skill | null>(skill), [busy, setBusy] = useState(''), [error, setError] = useState(''), [asking, setAsking] = useState(false), [model, setModel] = useState<ModelId>(MODELS[0].id), ctl = useRef<AbortController | null>(null), dirty = useRef(!!skill && !skill.updated), { synced } = useSkills();
  useEffect(() => { scrollTo(0, 0); return () => ctl.current?.abort(); }, []);
  const edit = (o: Partial<Skill>) => { dirty.current = true; setS((x) => ({ ...(x ?? { id: `skill-${uid()}`, name: '', summary: '', rules: '', facts: '', from: '', updated: 0 }), ...o })); };
  const store = async (x: Skill) => { await saveSkill({ ...x, name: x.name.trim(), updated: Date.now() }); dirty.current = false; };
  const study = async (f: File) => {
    ctl.current?.abort(); const c = (ctl.current = new AbortController()); setError(''); setBusy('Opening the video'); let lock: WakeLockSentinel | undefined; try { lock = await navigator.wakeLock?.request('screen'); } catch { /* not allowed here */ }
    try {
      const got = await learn(f, model, s, { signal: c.signal, note: (t) => { if (!c.signal.aborted) setBusy(t); } }); if (c.signal.aborted) return;
      const next: Skill = { id: s?.id ?? `skill-${uid()}`, name: s?.name.trim() || got.name, summary: got.summary, rules: got.rules, facts: got.facts, from: [s?.from, f.name].filter(Boolean).join(', ').slice(-200), updated: 0 }; setS(next); await store(next);
    } catch (e) { if (!c.signal.aborted) setError((e as Error).message); } finally { void lock?.release().catch(() => undefined); if (ctl.current === c) setBusy(''); }
  };
  const done = async () => { ctl.current?.abort(); if (!s || !dirty.current) return onClose(); if (!s.name.trim() && !s.rules.trim()) return onClose(); if (!s.name.trim()) { setError('Give the skill a name'); return; } try { await store(s); onClose(); } catch (e) { setError((e as Error).message); } };
  const picker = (label: string, quiet = false) => <Files accept="video/*" className={`button wide${quiet ? ' quiet' : ''}`} onFiles={(f) => void study(f[0])}><Film />{label}</Files>;
  return <div className="flow">
    <header className="bar"><button className="icon" aria-label="Back" onClick={() => void done()}><ArrowLeft /></button><b className="cut">{s?.name || 'New edit skill'}</b></header>
    <main className="skill">{!s && <h1>Teach a style</h1>}{error && <p className="error" role="alert">{error}</p>}
      {busy ? <Working text={busy} onStop={() => { ctl.current?.abort(); setBusy(''); }} /> : !s ? <>
        <p className="lead">Choose a video whose editing you like. The app measures its cuts, beat and colours, and Claude writes the style down as rules you can change. The video stays on this device. Claude sees still frames from it.</p>
        <Choice label="Made by" value={model} options={MODELS.map((m) => ({ value: m.id, name: m.name }))} onChange={setModel} />
        {picker('Learn from a video')}<button className="button quiet wide" onClick={() => edit({})}><PenLine />Write it yourself</button></> : <>
        <label className="field"><span>Name</span><input value={s.name} maxLength={60} placeholder="My football style" onChange={(e) => edit({ name: e.target.value })} /></label>
        <label className="field"><span>Rules, one on each line</span><textarea className="rules" rows={8} value={s.rules} maxLength={6000} placeholder={'Open on the best moment\nCut on every second beat\nOne word of text at a time, large, in Anton'} onChange={(e) => edit({ rules: e.target.value })} /></label>
        <p className="lead">Claude follows these when you choose this skill. Change anything you do not agree with.</p>
        {s.facts && <><h2>Measured in the last video</h2><ul className="measured">{s.facts.split('\n').map((x) => <li key={x}>{x}</li>)}</ul></>}
        {picker(s.facts ? 'Learn from another video' : 'Learn from a video', true)}
        {!synced && !!skill?.updated && <p className="lead">This skill is kept on this device for now.</p>}
        {!!skill?.updated && (asking ? <button className="button danger wide" autoFocus onBlur={() => setAsking(false)} onClick={() => deleteSkill(s.id).then(() => { dirty.current = false; onClose(); }, (e: Error) => setError(e.message))}>Delete for good</button> : <button className="button quiet wide" onClick={() => setAsking(true)}>Delete skill</button>)}</>}
    </main>
    {s && !busy && <footer><button className="button" onClick={() => void done()}>Done</button></footer>}
  </div>;
}
