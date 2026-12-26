import type { Project } from './types';

/** Projects and their files stay in this browser. */
let open: Promise<IDBDatabase> | null = null;
const db = () => (open ??= new Promise((ok, no) => { const q = indexedDB.open('firstcut', 1); q.onupgradeneeded = () => { q.result.createObjectStore('projects', { keyPath: 'id' }); q.result.createObjectStore('files'); }; q.onsuccess = () => ok(q.result); q.onerror = () => no(q.error); }));
async function tx<T>(store: string, mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T>): Promise<T> {
  const t = (await db()).transaction(store, mode), r = fn(t.objectStore(store));
  return new Promise((ok, no) => { t.oncomplete = () => ok(r.result); t.onerror = t.onabort = () => no(t.error ?? r.error); });
}
export interface Saved<F = unknown> { id: string; project: Project; flow: F }
export const saveProject = (s: Saved) => tx('projects', 'readwrite', (o) => o.put(s));
export const allProjects = <F,>() => tx('projects', 'readonly', (o) => o.getAll()) as Promise<Saved<F>[]>;
export const saveFile = (pid: string, mid: string, f: Blob) => tx('files', 'readwrite', (o) => o.put(f, `${pid}/${mid}`));
export const loadFile = (pid: string, mid: string) => tx('files', 'readonly', (o) => o.get(`${pid}/${mid}`)) as Promise<Blob | undefined>;
export const deleteFile = (pid: string, mid: string) => tx('files', 'readwrite', (o) => o.delete(`${pid}/${mid}`));
export async function deleteProject(pid: string) { await tx('files', 'readwrite', (o) => o.delete(IDBKeyRange.bound(`${pid}/`, `${pid}/\uffff`))); await tx('projects', 'readwrite', (o) => o.delete(pid)); }
