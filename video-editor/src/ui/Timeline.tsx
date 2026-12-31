import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { ZoomIn, ZoomOut } from 'lucide-react';
import { CanvasSink } from 'mediabunny';
import { openInput } from '../project/media';
import { duration, MIN, patchItem, shotStarts } from '../project/ops';
import type { Project } from '../project/types';
import type { Player } from '../render/player';

const posters = new Map<string, string>();
function usePosters(p: Project, file: (id: string) => Blob | undefined) {
  const [, bump] = useState(0), ids = p.media.filter((m) => m.kind !== 'audio').map((m) => m.id).join();
  useEffect(() => { let on = true; void (async () => { for (const m of p.media) { const k = `${p.id}/${m.id}`, f = file(m.id); if (m.kind === 'audio' || posters.has(k) || !f) continue; posters.set(k, ''); try { const c = new OffscreenCanvas(72, 104), x = c.getContext('2d')!; const put = (i: CanvasImageSource, w: number, h: number) => { const z = Math.max(72 / w, 104 / h); x.drawImage(i, (72 - w * z) / 2, (104 - h * z) / 2, w * z, h * z); };
    if (m.kind === 'image') { const b = await createImageBitmap(f); put(b, b.width, b.height); b.close(); } else { const input = openInput(f), g = await new CanvasSink((await input.getPrimaryVideoTrack())!, { width: 160 }).getCanvas(m.duration / 3); if (g) put(g.canvas, g.canvas.width, g.canvas.height); input.dispose(); }
    posters.set(k, URL.createObjectURL(await c.convertToBlob({ type: 'image/jpeg' }))); if (on) bump((n) => n + 1); } catch { /* the shot keeps its plain colour */ } } })(); return () => { on = false; }; }, [ids]); // eslint-disable-line
}
function lanes<T extends { start: number; dur: number }>(items: T[]) { const ends: number[] = []; return [...items].sort((a, b) => a.start - b.start).map((x) => { let i = ends.findIndex((e) => e <= x.start + 0.001); if (i < 0) i = ends.length; ends[i] = x.start + x.dur; return { x, lane: i }; }); }
type Drag = { id: string; mode: 'move' | 'l' | 'r'; x: number; base: Project; moved: boolean };

export function Timeline({ p, player, file, selected, onSelect, onChange }: { p: Project; player: Player | null; file: (id: string) => Blob | undefined; selected: string; onSelect: (id: string) => void; onChange: (p: Project, label: string) => void }) {
  const box = useRef<HTMLDivElement>(null), [px, setPx] = useState(56), [half, setHalf] = useState(180), own = useRef(false), drag = useRef<Drag | null>(null), total = duration(p), starts = useMemo(() => shotStarts(p.shots), [p.shots]);
  usePosters(p, file);
  useLayoutEffect(() => { const el = box.current!, o = new ResizeObserver(() => setHalf(el.clientWidth / 2)); o.observe(el); return () => o.disconnect(); }, []);
  const place = (t: number) => { const el = box.current; if (!el) return; const to = Math.round(t * px); if (Math.abs(el.scrollLeft - to) > 0.5) { own.current = true; el.scrollLeft = to; } };
  useLayoutEffect(() => { place(player?.t ?? 0); }, [px, half, player]);
  useEffect(() => { const el = box.current!; const tick = (e: Event) => place((e as CustomEvent<number>).detail); el.addEventListener('tick', tick); return () => el.removeEventListener('tick', tick); });
  // Beats of the main song in timeline time, used for snapping and the ruler.
  const beats = useMemo(() => p.sounds.filter((s) => s.role === 'music').flatMap((s) => (p.media.find((m) => m.id === s.mediaId)?.beats ?? []).map((b) => b - s.in + s.start).filter((b) => b >= s.start && b <= s.start + s.dur)), [p.sounds, p.media]);
  const snap = (t: number, extra: number[] = []) => { let best = t, d = 8 / px; for (const x of [...beats, ...extra]) if (Math.abs(x - t) < d) { d = Math.abs(x - t); best = x; } return best; };
  const down = (e: React.PointerEvent, id: string, mode: Drag['mode']) => { if (id !== selected || e.button) return; e.stopPropagation(); (e.currentTarget as Element).setPointerCapture(e.pointerId); drag.current = { id, mode, x: e.clientX, base: p, moved: false }; };
  const move = (e: React.PointerEvent) => {
    const d = drag.current; if (!d) return; const dt = (e.clientX - d.x) / px; if (!d.moved && Math.abs(dt * px) < 4) return; d.moved = true;
    const b = d.base, i = b.shots.findIndex((s) => s.id === d.id), item = b.layers.find((l) => l.id === d.id) ?? b.sounds.find((s) => s.id === d.id); let next = b;
    if (i >= 0) { const s = b.shots[i], a = shotStarts(b.shots)[i]; if (d.mode === 'r') next = patchItem(b, d.id, { dur: Math.max(MIN, snap(a + s.dur + dt) - a) }); if (d.mode === 'l') { const k = Math.min(s.dur - MIN, Math.max(s.mediaId ? -s.in / s.speed : -60, dt)); next = patchItem(b, d.id, { in: s.in + k * s.speed, dur: s.dur - k }); } }
    else if (item) { const marks = shotStarts(b.shots), clip = 'role' in item && item.mediaId ? item.in : null; if (d.mode === 'move') next = patchItem(b, d.id, { start: Math.min(Math.max(0, snap(item.start + dt, marks)), Math.max(0, total - MIN)) }); if (d.mode === 'r') next = patchItem(b, d.id, { dur: Math.max(MIN, snap(item.start + item.dur + dt, marks) - item.start) }); if (d.mode === 'l') { const at = Math.min(item.start + item.dur - MIN, Math.max(clip === null ? 0 : Math.max(0, item.start - clip), snap(item.start + dt, marks))), k = at - item.start; next = patchItem(b, d.id, { start: at, dur: item.dur - k, ...(clip === null ? {} : { in: clip + k }) }); } }
    onChange(next, `drag-${d.id}-${d.x}`);
  };
  const up = () => { drag.current = null; };
  const item = (id: string, start: number, dur: number, cls: string, label: string, style: React.CSSProperties = {}) => <div key={id} className={`item ${cls}`} data-on={id === selected || undefined} style={{ left: start * px, width: Math.max(10, dur * px - 2), ...style }} onPointerDown={(e) => down(e, id, 'move')} onPointerMove={move} onPointerUp={up} onPointerCancel={up}>
    <button aria-pressed={id === selected} aria-label={`${label}, ${dur.toFixed(1)} seconds`} onClick={() => onSelect(id === selected ? '' : id)}><span>{label}</span></button>
    {id === selected && <><i className="l" onPointerDown={(e) => down(e, id, 'l')} onPointerMove={move} onPointerUp={up} /><i className="r" onPointerDown={(e) => down(e, id, 'r')} onPointerMove={move} onPointerUp={up} /></>}</div>;
  const L = lanes(p.layers), S = lanes(p.sounds), nl = Math.max(0, ...L.map((l) => l.lane + 1)), ns = Math.max(0, ...S.map((l) => l.lane + 1)), step = px > 90 ? 1 : px > 34 ? 2 : px > 14 ? 5 : 15;
  return <div className="timeline">
    <div className="track-scroll" ref={box} tabIndex={0} role="slider" aria-label="Playhead" aria-valuemin={0} aria-valuemax={+total.toFixed(1)} aria-valuenow={+(player?.t ?? 0).toFixed(1)}
      onKeyDown={(e) => { if (e.target !== e.currentTarget) return; const d = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (d && player) { e.preventDefault(); player.seek(player.t + (d * (e.shiftKey ? 30 : 1)) / p.fps); } }}
      onPointerDown={() => { if (player?.playing) player.pause(); }} onWheel={() => { if (player?.playing) player.pause(); }}
      onScroll={(e) => { if (own.current) { own.current = false; return; } if (player && !player.playing && !drag.current) { const t = e.currentTarget.scrollLeft / px; if (Math.abs(t - player.t) > 0.5 / px) player.seek(t); } }}>
      <div className="tracks" style={{ width: total * px + half * 2, paddingLeft: half }}>
        <div className="ruler">{Array.from({ length: Math.floor(total / step) + 1 }, (_, i) => <span key={i} style={{ left: half + i * step * px }}>{i * step}s</span>)}</div>
        {nl > 0 && <div className="lane" style={{ height: nl * 30 }}>{L.map(({ x, lane }) => item(x.id, x.start, x.dur, x.kind, x.kind === 'text' ? x.text : x.name, { top: lane * 30 }))}</div>}
        <div className="lane shots">{p.shots.map((s, i) => { const m = p.media.find((x) => x.id === s.mediaId), u = m && posters.get(`${p.id}/${m.id}`); return item(s.id, starts[i], s.dur, 'shot', m?.name ?? 'Background', u ? { backgroundImage: `url(${u})` } : { backgroundColor: s.bg }); })}</div>
        {ns > 0 && <div className="lane" style={{ height: ns * 30 }}>{S.map(({ x, lane }) => item(x.id, x.start, x.dur, x.role, x.sfx ?? p.media.find((m) => m.id === x.mediaId)?.name ?? 'Sound', { top: lane * 30 }))}</div>}
      </div>
    </div>
    <div className="playhead" aria-hidden />
    <div className="zoom"><button className="icon" aria-label="Zoom out" onClick={() => setPx((v) => Math.max(8, v / 1.5))}><ZoomOut /></button><button className="icon" aria-label="Zoom in" onClick={() => setPx((v) => Math.min(260, v * 1.5))}><ZoomIn /></button></div>
  </div>;
}
