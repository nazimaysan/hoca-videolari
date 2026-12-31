import { useRef, useState } from 'react';
import { ArrowRight, ChevronRight, Plus, Scissors, Trash2 } from 'lucide-react';
import { MODELS, type ModelId } from '../ai/claude';
import { duration, SIZES, type Ratio } from '../project/ops';
import { KIND_OF, RECIPES, type Recipe } from '../skills/recipes';
import { useSkills, type Skill } from '../skills/store';
import type { Doc } from './App';
import { Choice, clock, uidSkill } from './bits';

const KINDS = ['Football edit', 'Motion graphics', 'Story Short', 'Film edit', 'Coffee and food'] as const;
const HINT: Record<string, string> = { 'Coffee and food': 'My morning latte, from the empty cup to the last pour, about 20 seconds with the real sounds', 'Football edit': 'A 20 second edit of a free kick, slow before the strike, then fast cuts on the drop', 'Motion graphics': 'A phone spins in, wakes up and opens my app, then three features appear', 'Story Short': 'A 40 second story about a coach who shrinks a little every day', 'Film edit': 'A calm, sad character edit with long shots that speed up at the chorus' };
const KEY = 'firstcut-draft', draft = () => { try { return localStorage.getItem(KEY) ?? ''; } catch { return ''; } }, keep = (v: string) => { try { localStorage.setItem(KEY, v); } catch { /* storage is off */ } };

export function Home({ saved, error, onCreate, onOpen, onDelete, onTeach }: { onTeach: (s: Skill | null) => void; saved: Doc[] | null; error: string; onCreate: (o: { prompt: string; ratio: Ratio; kind: string; model: ModelId; manual?: boolean; skill: Skill | null }) => void; onOpen: (d: Doc) => void; onDelete: (id: string) => void }) {
  const [prompt, setPrompt] = useState(draft), [kind, setKind] = useState<string>(KINDS[0]), [ratio, setRatio] = useState<Ratio>('9:16'), [model, setModel] = useState<ModelId>(MODELS[0].id), [asking, setAsking] = useState(''), [use, setUse] = useState(''), { list: skills } = useSkills(), skill: Skill | null = skills.find((x) => x.id === use) ?? RECIPES.find((x) => x.id === use) ?? null, box = useRef<HTMLTextAreaElement>(null);
  const choose = (id: string) => { setUse(id); if (KIND_OF[id]) setKind(KIND_OF[id]); };
  const pick = (r: Recipe) => { if (use === r.id) return setUse(''); choose(r.id); box.current?.focus({ preventScroll: true }); scrollTo({ top: 0, behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth' }); };
  const go = (manual?: boolean) => { keep(''); onCreate({ prompt: prompt.trim(), ratio, kind, model, manual, skill: skill && { id: skill.id, name: skill.name, summary: skill.summary, rules: skill.rules, facts: skill.facts, from: skill.from, updated: skill.updated } }); };
  return <main className="home">
    <header className="brand"><Scissors /><b>Firstcut</b></header>
    <form onSubmit={(e) => { e.preventDefault(); if (prompt.trim()) go(); }}>
      <h1><label htmlFor="prompt">What are we cutting?</label></h1>
      <textarea ref={box} id="prompt" rows={4} value={prompt} placeholder={HINT[kind]} onChange={(e) => { setPrompt(e.target.value); keep(e.target.value); }} />
      <Choice label="Kind of video" value={kind} options={KINDS} onChange={setKind} />
      <div><span className="label">Edit style</span><Choice label="Edit style" value={skill ? use : ''} options={[{ value: '', name: 'Find one for me' }, ...RECIPES.map((x) => ({ value: x.id, name: x.name })), ...skills.map((x) => ({ value: x.id, name: x.name }))]} onChange={choose} />{skill?.summary && <small>{skill.summary}</small>}</div>
      <div className="pair"><div><span className="label">Format</span><Choice label="Format" value={ratio} options={Object.keys(SIZES) as Ratio[]} onChange={setRatio} /></div>
        <div><span className="label">Made by</span><Choice label="Made by" value={model} options={MODELS.map((m) => ({ value: m.id, name: m.name }))} onChange={setModel} /><small>{MODELS.find((m) => m.id === model)!.note}</small></div></div>
      <button className="button wide" disabled={!prompt.trim()}>{skill ? 'Continue' : 'Find references'}<ArrowRight /></button>
      <button type="button" className="button quiet wide" onClick={() => go(true)}>Edit by hand instead</button>
    </form>
    {error && <p className="error" role="alert">{error}</p>}
    <section className="projects"><h2>Edit recipes</h2><p className="lead">Learned from real edits. Watch the example, then use the same style on your clips.</p>
      <ul className="recipes">{RECIPES.map((r) => <li key={r.id}>
        <video src={`${r.clip}.mp4`} poster={`${r.clip}.jpg`} controls playsInline preload="none" aria-label={`Example of ${r.name}`} onPlay={(e) => document.querySelectorAll<HTMLVideoElement>('.recipes video').forEach((v) => { if (v !== e.currentTarget) v.pause(); })} />
        <b>{r.name}</b><p>{r.summary}</p><small>{r.shows}</small>
        <details><summary>What it learned</summary><p>Measured in {r.from}:</p><ul>{r.facts.split('\n').map((x) => <li key={x}>{x}</li>)}</ul><button type="button" className="button quiet" onClick={() => onTeach({ id: uidSkill(), name: `My ${r.name.toLowerCase()}`, summary: r.summary, rules: r.rules, facts: r.facts, from: r.from, updated: 0 })}>Copy and change the rules</button></details>
        <button type="button" className={`button wide${use === r.id ? '' : ' quiet'}`} aria-pressed={use === r.id} onClick={() => pick(r)}>{use === r.id ? 'Using this style' : 'Use this style'}</button>
      </li>)}</ul>
      <small>Tears of Steel © Blender Foundation, <a href="https://mango.blender.org" target="_blank" rel="noreferrer">mango.blender.org</a>, <a href="https://creativecommons.org/licenses/by/3.0/" target="_blank" rel="noreferrer">CC BY 3.0</a>. Shortened, and recut for Character hype.</small></section>
    <section className="projects"><h2>Your edit skills</h2>{!skills.length && <p className="lead">Show the app a video whose editing you like, and it can make yours the same way.</p>}<ul className="skills">{skills.map((x) => <li key={x.id}><button className="project" onClick={() => onTeach(x)}><b>{x.name}</b><span>{x.summary || x.rules.split('\n')[0]}</span></button><ChevronRight /></li>)}</ul><button className="button quiet wide" onClick={() => onTeach(null)}><Plus />New edit skill</button></section>
    {!!saved?.length && <section className="projects"><h2>Your projects</h2><ul>{saved.map((d) => <li key={d.id}>
      <button className="project" onClick={() => onOpen(d)}><b>{d.project.name}</b><span>{d.flow.stage === 'edit' ? clock(duration(d.project)) : 'In progress'}, {new Date(d.project.updated).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })}</span></button>
      {asking === d.id ? <button className="button danger" onClick={() => onDelete(d.id)} onBlur={() => setAsking('')} autoFocus>Delete project</button> : <button className="icon" aria-label={`Delete ${d.project.name}`} onClick={() => setAsking(d.id)}><Trash2 /></button>}
    </li>)}</ul></section>}
  </main>;
}
