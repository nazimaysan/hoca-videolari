import { useState } from 'react';
import { ArrowRight, ChevronRight, Plus, Scissors, Trash2 } from 'lucide-react';
import { MODELS, type ModelId } from '../ai/claude';
import { duration, SIZES, type Ratio } from '../project/ops';
import { useSkills, type Skill } from '../skills/store';
import type { Doc } from './App';
import { Choice, clock } from './bits';

const KINDS = ['Football edit', 'Motion graphics', 'Story Short', 'Film edit'] as const;
const HINT: Record<string, string> = { 'Football edit': 'A 20 second edit of a free kick, slow before the strike, then fast cuts on the drop', 'Motion graphics': 'A phone spins in, wakes up and opens my app, then three features appear', 'Story Short': 'A 40 second story about a coach who shrinks a little every day', 'Film edit': 'A calm, sad character edit with long shots that speed up at the chorus' };
const KEY = 'firstcut-draft', draft = () => { try { return localStorage.getItem(KEY) ?? ''; } catch { return ''; } }, keep = (v: string) => { try { localStorage.setItem(KEY, v); } catch { /* storage is off */ } };

export function Home({ saved, error, onCreate, onOpen, onDelete, onTeach }: { onTeach: (s: Skill | null) => void; saved: Doc[] | null; error: string; onCreate: (o: { prompt: string; ratio: Ratio; kind: string; model: ModelId; manual?: boolean; skill: Skill | null }) => void; onOpen: (d: Doc) => void; onDelete: (id: string) => void }) {
  const [prompt, setPrompt] = useState(draft), [kind, setKind] = useState<string>(KINDS[0]), [ratio, setRatio] = useState<Ratio>('9:16'), [model, setModel] = useState<ModelId>(MODELS[0].id), [asking, setAsking] = useState(''), [use, setUse] = useState(''), { list: skills } = useSkills(), skill = skills.find((x) => x.id === use) ?? null;
  const go = (manual?: boolean) => { keep(''); onCreate({ prompt: prompt.trim(), ratio, kind, model, manual, skill }); };
  return <main className="home">
    <header className="brand"><Scissors /><b>Firstcut</b></header>
    <form onSubmit={(e) => { e.preventDefault(); if (prompt.trim()) go(); }}>
      <h1><label htmlFor="prompt">What are we cutting?</label></h1>
      <textarea id="prompt" rows={4} value={prompt} placeholder={HINT[kind]} onChange={(e) => { setPrompt(e.target.value); keep(e.target.value); }} />
      <Choice label="Kind of video" value={kind} options={KINDS} onChange={setKind} />
      {!!skills.length && <div><span className="label">Edit skill</span><Choice label="Edit skill" value={skill ? use : ''} options={[{ value: '', name: 'None' }, ...skills.map((x) => ({ value: x.id, name: x.name }))]} onChange={setUse} />{skill?.summary && <small>{skill.summary}</small>}</div>}
      <div className="pair"><div><span className="label">Format</span><Choice label="Format" value={ratio} options={Object.keys(SIZES) as Ratio[]} onChange={setRatio} /></div>
        <div><span className="label">Made by</span><Choice label="Made by" value={model} options={MODELS.map((m) => ({ value: m.id, name: m.name }))} onChange={setModel} /><small>{MODELS.find((m) => m.id === model)!.note}</small></div></div>
      <button className="button wide" disabled={!prompt.trim()}>{skill ? 'Continue' : 'Find references'}<ArrowRight /></button>
      <button type="button" className="button quiet wide" onClick={() => go(true)}>Edit by hand instead</button>
    </form>
    {error && <p className="error" role="alert">{error}</p>}
    <section className="projects"><h2>Your edit skills</h2>{!skills.length && <p className="lead">Show the app a video whose editing you like, and it can make yours the same way.</p>}<ul className="skills">{skills.map((x) => <li key={x.id}><button className="project" onClick={() => onTeach(x)}><b>{x.name}</b><span>{x.summary || x.rules.split('\n')[0]}</span></button><ChevronRight /></li>)}</ul><button className="button quiet wide" onClick={() => onTeach(null)}><Plus />New edit skill</button></section>
    {!!saved?.length && <section className="projects"><h2>Your projects</h2><ul>{saved.map((d) => <li key={d.id}>
      <button className="project" onClick={() => onOpen(d)}><b>{d.project.name}</b><span>{d.flow.stage === 'edit' ? clock(duration(d.project)) : 'In progress'}, {new Date(d.project.updated).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })}</span></button>
      {asking === d.id ? <button className="button danger" onClick={() => onDelete(d.id)} onBlur={() => setAsking('')} autoFocus>Delete project</button> : <button className="icon" aria-label={`Delete ${d.project.name}`} onClick={() => setAsking(d.id)}><Trash2 /></button>}
    </li>)}</ul></section>}
  </main>;
}
