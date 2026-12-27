import type { Db, User } from '../skills/store';

/** The part of the Claude page runtime this app uses. */
interface Opts { model?: string; modelTier?: string; effort?: string; webSearch?: boolean; images?: Blob[]; signal?: AbortSignal; cache?: boolean; onText?: (u: { text: string }) => void }
interface Sample { (input: string, o?: Opts): Promise<{ text: string; truncated: boolean; modelApplied?: string; modelTierApplied?: string }>; limits(): Promise<{ images?: { maxCount: number }; webSearch?: object }> }
interface Downloads { save(r: { filename: string; data: Blob }): Promise<unknown> }
declare global { interface Window { claude?: { use(n: 'sample'): Promise<Sample | null>; use(n: 'downloads'): Promise<Downloads | null>; use(n: 'db'): Promise<Db | null>; use(n: 'user'): Promise<User | null> } } }

export const MODELS = [{ id: 'claude-opus-5-6', name: 'Opus 5.6', tier: 'complex', note: 'Best edits, slower' }, { id: 'claude-sonnet-5-6', name: 'Sonnet 5.6', tier: 'default', note: 'Faster, uses less of your limit' }] as const;
export type ModelId = (typeof MODELS)[number]['id'];
export class AskError extends Error { constructor(public code: string, m: string) { super(m); } }
const COPY: Record<string, string> = {
  not_granted: 'Claude was not allowed on this page. Reload and choose Allow to use it', sampling_disabled: 'Claude is not available for this account', session_expired: 'Your Claude session ended. Sign in again and reload',
  rate_limited: 'Claude is busy or you reached your usage limit. Try again later', refused: 'Claude declined this request. Try describing it differently', cancelled: 'Stopped', invalid_json: 'Claude sent an answer the app could not read. Try again', prompt_too_large: 'This project is too large to send. Remove some clips', web_search_unavailable: 'Web search is not available here',
};
let used = '';
/** Which model really answered last, since Claude may switch. */
export const answeredBy = () => used;
export const images = async () => { const s = await window.claude?.use('sample'); return (await s?.limits().catch(() => null))?.images?.maxCount ?? 0; };

export async function ask(prompt: string, o: { model: ModelId; signal?: AbortSignal; webSearch?: boolean; images?: Blob[]; effort?: 'low' | 'medium' | 'high' }): Promise<string> {
  const s = await window.claude?.use('sample');
  if (!s) throw new AskError('unavailable', 'Claude is only available when this page is open in Claude. You can still edit by hand');
  const lim = await s.limits().catch(() => null), pics = lim?.images ? o.images?.slice(0, lim.images.maxCount) : undefined;
  if (o.webSearch && !lim?.webSearch) throw new AskError('web_search_unavailable', COPY.web_search_unavailable);
  try {
    const r = await s(prompt, { model: o.model, modelTier: MODELS.find((m) => m.id === o.model)!.tier, effort: o.effort ?? 'medium', cache: false, signal: o.signal, ...(o.webSearch ? { webSearch: true } : {}), ...(pics?.length ? { images: pics } : {}) });
    used = MODELS.find((m) => m.id === r.modelApplied)?.name ?? (r.modelApplied || 'another Claude model');
    if (r.truncated) throw new AskError('invalid_json', 'The answer was cut short. Try a shorter video');
    return r.text;
  } catch (e) { if (e instanceof AskError) throw e; const c = (e as { code?: string })?.code ?? 'upstream_error'; throw new AskError(c, COPY[c] ?? 'Could not reach Claude. Check your connection and try again'); }
}
/** Reads the JSON value out of a reply that may have text or a code fence around it. */
export function readJson(text: string): Record<string, unknown> {
  const fence = [...text.matchAll(/```(?:json)?\s*([\s\S]*?)```/g)].map((m) => m[1]);
  for (const s of [text, ...fence.reverse(), text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1)]) { try { const v = JSON.parse(s); if (v && typeof v === 'object' && !Array.isArray(v)) return v; } catch { /* try the next form */ } }
  throw new AskError('invalid_json', COPY.invalid_json);
}
export async function askJson(prompt: string, o: Parameters<typeof ask>[1]) { return readJson(await ask(prompt, o)); }
export async function saveFile(filename: string, data: Blob) {
  const d = await window.claude?.use('downloads');
  if (d) { try { await d.save({ filename, data }); } catch (e) { const c = (e as { code?: string }).code; throw new Error(c === 'declined' ? 'The save was cancelled' : c === 'host_unavailable' ? 'This app cannot save files. Open the page in Chrome to save' : c === 'too_large' ? 'The file is too large to save here. Export at 720p' : 'Could not save the file. Try again'); } return; }
  const a = document.createElement('a'); a.href = URL.createObjectURL(data); a.download = filename; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 60000);
}
