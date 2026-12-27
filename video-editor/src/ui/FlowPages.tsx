import { useEffect, useRef, useState, type ReactNode } from 'react';
import { ArrowLeft, Download, ExternalLink, Film, Image, Music, Plus, Trash2 } from 'lucide-react';
import { answeredBy } from '../ai/claude';
import { build, canSave, fileOf, findMedia, findRefs, makeQuestions, type Find, type Flow, type Stage } from '../ai/flow';
import { watch } from '../ai/watch';
import { quickCut } from '../project/ops';
import type { Session } from './App';
import { hear } from '../audio/hear';
import { clock, Files, Working } from './bits';

const STEPS: [Stage, string][] = [['refs', 'References'], ['questions', 'Questions'], ['finds', 'Songs and clips'], ['files', 'Your files'], ['build', 'Build']];
const LABEL: Partial<Record<string, string>> = { pace: 'Pace', transitions: 'Transitions', text: 'Text', colour: 'Colour', sound: 'Sound' };

export function FlowPages({ s }: { s: Session }) {
  const { flow, project } = s.doc, at = STEPS.findIndex(([k]) => k === flow.stage), [busy, setBusy] = useState(''), [error, setError] = useState(''), ctl = useRef<AbortController | null>(null), started = useRef(''), live = useRef(true), latest = useRef(s); latest.current = s;
  useEffect(() => { live.current = true; return () => { live.current = false; ctl.current?.abort(); }; }, []);
  const run = async (text: string, job: (r: { signal: AbortSignal; note: (t: string) => void }) => Promise<void>) => {
    ctl.current?.abort(); const c = (ctl.current = new AbortController()); setBusy(text); setError('');
    let lock: WakeLockSentinel | undefined; try { lock = await navigator.wakeLock?.request('screen'); } catch { /* not allowed here */ }
    try { await job({ signal: c.signal, note: (t) => { if (ctl.current === c && live.current) setBusy(t); } }); } catch (e) { if (live.current && ctl.current === c && !c.signal.aborted) setError((e as Error).message); } finally { void lock?.release().catch(() => undefined); if (live.current && ctl.current === c) setBusy(''); }
  };
  const on = (r: { signal: AbortSignal }, f: Partial<Flow>) => { if (!r.signal.aborted) latest.current.setFlow(f); };
  const refs = () => run('Searching for similar edits', async (r) => on(r, await findRefs(project, flow, r, flow.refs)));
  const questions = () => run('Preparing a few questions', async (r) => on(r, { questions: await makeQuestions(project, flow, r) }));
  const finds = () => run('Looking for songs and clips', async (r) => on(r, await findMedia(project, flow, r)));
  const make = () => run('Starting', async (r) => { const s0 = latest.current, heard = await hear(s0.doc.project, s0.file, s0.learn, r), seen = await watch(heard, s0.file, s0.learn, s0.doc.flow.model, r), out = await build(seen, s0.doc.flow, latest.current.file, r); if (r.signal.aborted) return; latest.current.setProject({ ...out.project, media: latest.current.doc.project.media }); on(r, { stage: 'edit', chat: [{ who: 'claude', text: `${out.note}\nMade by ${answeredBy()}.` }] }); });
  // Each page starts its own work once. A failure waits for the person to try again.
  useEffect(() => { if (started.current === flow.stage) return; started.current = flow.stage; if (flow.stage === 'refs' && !flow.refs.length) void refs(); if (flow.stage === 'questions' && !flow.questions.length) void questions(); if (flow.stage === 'finds' && !flow.songs.length && !flow.clips.length) void finds(); if (flow.stage === 'build') void make(); });
  const go = (stage: Stage) => { ctl.current?.abort(); setBusy(''); setError(''); s.setFlow({ stage }); scrollTo(0, 0); };
  const again = { refs, questions, finds, build: make, files: () => undefined, edit: () => undefined }[flow.stage];

  let body: ReactNode = null, foot: ReactNode = null;
  if (flow.stage === 'refs' && flow.refs.length) {
    body = <>{flow.style?.summary && <p className="lead">{flow.style.summary}</p>}<dl className="facts">{Object.entries(LABEL).map(([k, n]) => { const v = flow.style?.[k as 'pace']; return v ? <div key={k}><dt>{n}</dt><dd>{v}</dd></div> : null; })}</dl>
      <h2>Where this comes from</h2><ul className="rows">{flow.refs.map((r) => <li key={r.url}><a href={r.url} target="_blank" rel="noreferrer"><b>{r.title}<ExternalLink /></b><span>{r.why}</span></a></li>)}</ul></>;
    foot = <><button className="button quiet" onClick={refs}>Search again</button><button className="button" onClick={() => go('questions')}>Use this style</button></>;
  } else if (flow.stage === 'questions' && flow.questions.length) {
    body = flow.questions.map((q) => { const v = flow.answers[q.id] ?? '', set = (x: string) => s.setFlow({ answers: { ...flow.answers, [q.id]: x } }); return <fieldset key={q.id}><legend>{q.question}</legend><div className="choice">{q.options.map((o) => <button key={o} type="button" aria-pressed={v === o} onClick={() => set(v === o ? '' : o)}>{o}</button>)}</div><input aria-label="Your own answer" placeholder="Or write your own" value={q.options.includes(v) ? '' : v} onChange={(e) => set(e.target.value)} /></fieldset>; });
    foot = <button className="button" onClick={() => go('finds')}>{Object.values(flow.answers).some(Boolean) ? 'Continue' : 'Let Claude decide'}</button>;
  } else if (flow.stage === 'finds' && (flow.songs.length || flow.clips.length)) {
    body = <><p className="lead">Download saves a free file, or opens the page that has its download button. Watch opens a video that has none, so you need your own copy of it. Missing a clip is fine: Claude can draw that moment instead.</p><Finds name="Songs" items={flow.songs} /><Finds name="Clips" items={flow.clips} /></>;
    foot = <><button className="button quiet" onClick={finds}>Search again</button><button className="button" onClick={() => go('files')}>Add my files</button></>;
  } else if (flow.stage === 'files') {
    body = <FilesPage s={s} onBusy={setBusy} />;
    foot = <button className="button" disabled={!!busy} onClick={() => go('build')}>{project.media.length ? 'Build the edit' : 'Build without files'}</button>;
  }
  const skip = flow.stage === 'refs' ? () => go('questions') : flow.stage === 'questions' ? () => go('finds') : flow.stage === 'finds' ? () => go('files') : flow.stage === 'build' ? () => { s.setProject(quickCut(project)); s.setFlow({ stage: 'edit' }); } : null;
  return <div className="flow">
    <header className="bar"><button className="icon" aria-label={at ? 'Previous step' : 'All projects'} onClick={() => (at ? go(STEPS[at - 1][0]) : s.close())}><ArrowLeft /></button><b className="cut">{project.name}</b><span className="count">{at + 1} of {STEPS.length}</span></header>
    <nav aria-label="Steps"><ol>{STEPS.map(([k, n], i) => <li key={k} aria-current={i === at ? 'step' : undefined} className={i < at ? 'done' : ''}>{i < at ? <button onClick={() => go(k)}>{n}</button> : n}</li>)}</ol></nav>
    <main><h1>{STEPS[at][1]}</h1>{error && <div className="problem" role="alert"><p>{error}</p><div><button className="button" onClick={again}>Try again</button>{skip && <button className="button quiet" onClick={skip}>{flow.stage === 'build' ? 'Make a simple cut' : 'Skip this step'}</button>}</div></div>}
      {busy && flow.stage !== 'files' ? <Working text={busy} onStop={() => { ctl.current?.abort(); setBusy(''); setError('Stopped'); }} /> : body}</main>
    {foot && (!busy || flow.stage === 'files') && <footer>{foot}</footer>}
  </div>;
}
function Finds({ name, items }: { name: string; items: Find[] }) {
  if (!items.length) return null;
  return <><h2>{name}</h2><ul className="rows">{items.map((x) => <li key={x.url + x.title}><div><b>{x.title}</b><span>{[x.by, x.source].filter(Boolean).join(', ')}</span><span>{x.why}</span>{x.page && <span>Opens: {x.page}</span>}{x.at && <span>Moment at {x.at}</span>}{!x.checked && <span>Link not checked</span>}<em className={x.free ? 'free' : ''}>{x.free ? 'Free' : 'Copyrighted'}</em></div><a className="button quiet" href={fileOf(x) ?? x.url} target="_blank" rel="noreferrer" aria-label={`${canSave(x.url) ? 'Download' : 'Watch'} ${x.title}`}>{canSave(x.url) ? <><Download />Download</> : <><ExternalLink />Watch</>}</a></li>)}</ul></>;
}
function FilesPage({ s, onBusy }: { s: Session; onBusy: (t: string) => void }) {
  const [reading, setReading] = useState(false), [errors, setErrors] = useState<string[]>([]), media = s.doc.project.media;
  const add = async (f: File[]) => { setReading(true); onBusy('Reading files'); setErrors([]); const r = await s.addFiles(f); setErrors(r.errors); setReading(false); onBusy(''); };
  return <><p className="lead">Add clips, photos and one song. They stay on this device. Claude sees a few still frames from each clip.</p>
    <div className="drop" onDragOver={(e) => e.preventDefault()} onDrop={(e) => { e.preventDefault(); void add([...e.dataTransfer.files]); }}><Files onFiles={add}><Plus />Add files</Files>{reading && <span role="status">Reading files and finding the beat</span>}</div>
    {errors.map((e) => <p key={e} className="error" role="alert">{e}</p>)}
    <ul className="rows">{media.map((m) => <li key={m.id}><div className="media">{m.kind === 'audio' ? <Music /> : m.kind === 'image' ? <Image /> : <Film />}<span><b className="cut">{m.name}</b><span>{m.kind === 'audio' ? `${clock(m.duration)}, ${m.bpm ? `${m.bpm} bpm` : 'no clear beat'}` : m.kind === 'image' ? `${m.width} x ${m.height}` : `${clock(m.duration)}, ${m.width} x ${m.height}`}</span></span></div><button className="icon" aria-label={`Remove ${m.name}`} onClick={() => s.removeMedia(m.id)}><Trash2 /></button></li>)}</ul></>;
}
