import { useSyncExternalStore } from 'react';

/** A way of editing the person taught the app. The rules are plain text, one per line, so they can be read and changed. */
export interface Skill { id: string; name: string; summary: string; rules: string; facts: string; from: string; updated: number }
interface Snap { id: string; data(): Record<string, unknown> | undefined }
interface Doc { set(d: object): Promise<void>; delete(): Promise<void> }
interface Col { doc(id: string): Doc; onSnapshot(next: (s: { docs: Snap[]; metadata: { fromCache: boolean } }) => void, error?: (e: unknown) => void): () => void }
export interface Db { collection(path: string): Col }
export interface User { id(): Promise<string | null> }

const KEY = 'firstcut-skills', text = (v: unknown, n: number) => (typeof v === 'string' ? v.slice(0, n) : '');
export function cleanSkill(v: Record<string, unknown> | undefined): Skill | null {
  const s = { id: text(v?.id, 60), name: text(v?.name, 60).trim(), summary: text(v?.summary, 300), rules: text(v?.rules, 6000), facts: text(v?.facts, 1500), from: text(v?.from, 200), updated: Number(v?.updated) || 0 };
  return /^skill-[\w-]+$/.test(s.id) && s.name ? s : null;
}
/** The newest copy of each skill, newest first. */
export function merge(...lists: Skill[][]) {
  const by = new Map<string, Skill>(); for (const s of lists.flat()) if ((by.get(s.id)?.updated ?? -1) < s.updated) by.set(s.id, s);
  return [...by.values()].sort((a, b) => b.updated - a.updated);
}
// Skills live in the person's private space on their account. Ones that could not be sent there wait on this device.
const waiting = (): Skill[] => { try { return (JSON.parse(localStorage.getItem(KEY) ?? '[]') as Record<string, unknown>[]).map(cleanSkill).filter((x) => !!x); } catch { return []; } };
const wait = (l: Skill[]) => { try { localStorage.setItem(KEY, JSON.stringify(l)); return true; } catch { return false; } };
let col: Col | null = null, remote: Skill[] = [], state: { list: Skill[]; synced: boolean } = { list: [], synced: false }, begun = false, sending = false;
const heard = new Set<() => void>(), tell = () => { state = { list: merge(waiting(), remote), synced: !!col && !waiting().length }; heard.forEach((f) => f()); };
async function send() {
  if (!col || sending) return; sending = true;
  try { for (let s = waiting()[0]; s; s = waiting()[0]) { const there = remote.find((x) => x.id === s.id); if (!there || there.updated < s.updated) await col.doc(s.id).set({ ...s }); remote = merge(remote, [s]); wait(waiting().filter((x) => x.id !== s.id || x.updated > s.updated)); } } catch { /* Stays on this device and is tried again next time. */ } finally { sending = false; tell(); }
}
async function begin() {
  if (begun) return; begun = true; tell();
  try {
    const [db, user] = await Promise.all([window.claude?.use('db'), window.claude?.use('user')]), id = await user?.id(); if (!db || !id) return;
    const c = db.collection(`data/users/${id}`);
    c.onSnapshot((s) => { remote = s.docs.map((d) => cleanSkill(d.data())).filter((x) => !!x); if (!s.metadata.fromCache) { col = c; if (waiting().length) void send(); } tell(); }, () => { col = null; tell(); });
  } catch { /* This device only. */ }
}
export function useSkills() { return useSyncExternalStore((f) => { heard.add(f); void begin(); return () => { heard.delete(f); }; }, () => state); }
export async function saveSkill(s: Skill) {
  if (!wait([...waiting().filter((x) => x.id !== s.id), s]) && !col) throw new Error('This browser is not saving anything, so the skill was not kept');
  tell(); await send();
}
export async function deleteSkill(id: string) {
  if (remote.some((x) => x.id === id)) { if (!col) throw new Error('Your account cannot be reached now. Try again later'); await col.doc(id).delete().catch(() => { throw new Error('The skill could not be deleted. Try again'); }); }
  remote = remote.filter((x) => x.id !== id); wait(waiting().filter((x) => x.id !== id)); tell();
}
