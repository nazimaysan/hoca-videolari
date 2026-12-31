import { useCallback, useEffect, useRef, useState } from 'react';
import type { Flow } from '../ai/flow';
import { MODELS, type ModelId } from '../ai/claude';
import { readMedia } from '../project/media';
import { newProject, type Ratio } from '../project/ops';
import { allProjects, deleteFile, deleteProject, loadFile, saveFile, saveProject, type Saved } from '../project/store';
import type { Media, Project } from '../project/types';
import { Editor } from './Editor';
import { FlowPages } from './FlowPages';
import { Home } from './Home';
import { SkillPage } from './SkillPage';
import type { Skill } from '../skills/store';

export type Doc = Saved<Flow>;
export interface Session {
  doc: Doc; file: (id: string) => Blob | undefined; saveError: string;
  setFlow: (f: Partial<Flow>) => void;
  /** Replaces the project. A label groups quick changes, such as one drag, into one undo step. */
  setProject: (p: Project, label?: string) => void;
  addFiles: (f: Iterable<File>) => Promise<{ added: string[]; errors: string[] }>; removeMedia: (id: string) => void;
  /** Stores what was found out about a file, without an undo step. */
  learn: (id: string, what: Partial<Media>) => Project;
  undo?: () => void; redo?: () => void; close: () => void;
}
const LAST = 'firstcut-open';
const remember = (id: string | null) => { try { if (id) sessionStorage.setItem(LAST, id); else sessionStorage.removeItem(LAST); } catch { /* storage is off */ } };

export function App() {
  const [saved, setSaved] = useState<Doc[] | null>(null), [doc, setDoc] = useState<Doc | null>(null), [past, setPast] = useState<Project[]>([]), [future, setFuture] = useState<Project[]>([]), [saveError, setSaveError] = useState(''), [teach, setTeach] = useState<{ skill: Skill | null } | null>(null);
  const files = useRef(new Map<string, Blob>()), cur = useRef<Doc | null>(null), label = useRef({ name: '', at: 0 }), timer = useRef(0);
  cur.current = doc;
  const refresh = useCallback(() => allProjects<Flow>().then((l) => setSaved(l.sort((a, b) => b.project.updated - a.project.updated)), () => { setSaved([]); setSaveError('This browser is not saving projects. Export before you close the page'); }), []);
  const put = useCallback((d: Doc) => { cur.current = d; setDoc(d); clearTimeout(timer.current); timer.current = window.setTimeout(() => saveProject(d).then(() => setSaveError(''), () => setSaveError('Storage is full, so changes are not being saved. Delete an old project')), 400); }, []);
  const open = useCallback(async (d: Doc) => { files.current = new Map(); await Promise.all(d.project.media.map(async (m) => { const f = await loadFile(d.id, m.id).catch(() => undefined); if (f) files.current.set(m.id, f); })); setPast([]); setFuture([]); setDoc(d); remember(d.id); }, []);
  useEffect(() => { void refresh(); let id: string | null = null; try { id = sessionStorage.getItem(LAST); } catch { /* storage is off */ } if (id) void allProjects<Flow>().then((l) => { const d = l.find((x) => x.id === id); if (d) void open(d); }).catch(() => undefined); }, [refresh, open]);

  const create = async (o: { prompt: string; ratio: Ratio; kind: string; model: ModelId; manual?: boolean; skill: Skill | null }) => {
    const p = newProject(o.prompt, o.ratio), d: Doc = { id: p.id, project: p, flow: { stage: o.manual ? 'edit' : o.skill ? 'questions' : 'refs', skill: o.skill, model: o.model, kind: o.kind, refs: [], style: null, questions: [], answers: {}, songs: [], clips: [], chat: [] } };
    await saveProject(d).catch(() => setSaveError('This browser is not saving projects. Export before you close the page')); await open(d);
  };
  if (!doc && teach) return <SkillPage skill={teach.skill} onClose={() => setTeach(null)} />;
  if (!doc) return <Home onTeach={(skill) => setTeach({ skill })} saved={saved} error={saveError} onCreate={create} onOpen={open} onDelete={async (id) => { await deleteProject(id); await refresh(); }} />;

  const setProject = (p: Project, name = '') => {
    const d = cur.current!, now = Date.now(), join = name && label.current.name === name && now - label.current.at < 1500; label.current = { name, at: now };
    if (!join) { setPast((h) => [...h.slice(-80), d.project]); setFuture([]); } put({ ...d, project: { ...p, updated: now } });
  };
  // Undo never brings back an old media list, because the files themselves are not undone.
  const step = (from: Project[], setFrom: typeof setPast, setTo: typeof setPast) => (from.length ? () => { const d = cur.current!; label.current.name = ''; setFrom(from.slice(0, -1)); setTo((h) => [...h, d.project]); put({ ...d, project: { ...from.at(-1)!, media: d.project.media.map((m) => { const old = from.at(-1)!.media.find((x) => x.id === m.id); return old ? { ...m, words: old.words ?? m.words, lang: old.lang ?? m.lang } : m; }) } }); } : undefined);
  const session: Session = {
    doc, saveError, file: (id) => files.current.get(id), setProject, undo: step(past, setPast, setFuture), redo: step(future, setFuture, setPast),
    setFlow: (f) => put({ ...cur.current!, flow: { ...cur.current!.flow, ...f } }),
    addFiles: async (l) => {
      const added: string[] = [], errors: string[] = [];
      for (const f of l) { try { const d = cur.current!, m = await readMedia(f, d.project); files.current.set(m.id, f); await saveFile(d.id, m.id, f).catch(() => setSaveError('Storage is full. This file will be gone after a reload')); const c = cur.current!; put({ ...c, project: { ...c.project, media: [...c.project.media, m] } }); added.push(m.id); } catch (e) { errors.push((e as Error).message || `${f.name} could not be opened`); } }
      return { added, errors };
    },
    learn: (id, what) => { const d = cur.current!, project = { ...d.project, media: d.project.media.map((m) => (m.id === id ? { ...m, ...what } : m)) }; put({ ...d, project }); return project; },
    removeMedia: (id) => { const d = cur.current!, p = d.project; put({ ...d, project: { ...p, media: p.media.filter((m) => m.id !== id), shots: p.shots.filter((s) => s.mediaId !== id), sounds: p.sounds.filter((s) => s.mediaId !== id) } }); files.current.delete(id); void deleteFile(d.id, id).catch(() => undefined); },
    close: () => { clearTimeout(timer.current); void saveProject(cur.current!).catch(() => undefined).then(refresh); remember(null); setDoc(null); },
  };
  return doc.flow.stage === 'edit' ? <Editor key={doc.id} s={session} /> : <FlowPages key={doc.id} s={session} />;
}
export const modelName = (id: ModelId) => MODELS.find((m) => m.id === id)!.name;
