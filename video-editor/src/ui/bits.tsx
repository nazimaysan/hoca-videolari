import { uid } from '../project/ops';
import { skipWatching } from '../ai/watch';
import { skipListening } from '../audio/hear';
import { useEffect, useRef, type ReactNode } from 'react';
import { X } from 'lucide-react';

export const clock = (t: number) => `${Math.floor(t / 60)}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
export function Choice<T extends string>({ label, value, options, onChange }: { label: string; value: T; options: readonly (T | { value: T; name: string })[]; onChange: (v: T) => void }) {
  return <div className="choice" role="group" aria-label={label}>{options.map((o) => { const v = typeof o === 'string' ? o : o.value; return <button key={v} type="button" aria-pressed={v === value} onClick={() => onChange(v)}>{typeof o === 'string' ? o : o.name}</button>; })}</div>;
}
export function Slide({ label, value, min, max, step = 0.01, show, onChange }: { label: string; value: number; min: number; max: number; step?: number; show?: (v: number) => string; onChange: (v: number) => void }) {
  return <label className="slide"><span>{label}</span><output>{show ? show(value) : `${Math.round(value * 100)}%`}</output><input type="range" min={min} max={max} step={step} value={value} onChange={(e) => onChange(+e.target.value)} /></label>;
}
export function Sheet({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLElement>(null), close = useRef(onClose); close.current = onClose;
  useEffect(() => { const before = document.activeElement as HTMLElement | null; ref.current?.focus({ preventScroll: true }); const key = (e: KeyboardEvent) => { if (e.key === 'Escape') close.current(); }; addEventListener('keydown', key); return () => { removeEventListener('keydown', key); before?.focus?.({ preventScroll: true }); }; }, []);
  return <section className="sheet" ref={ref} tabIndex={-1} aria-label={title}><header><h2>{title}</h2><button className="icon" aria-label="Close" onClick={onClose}><X /></button></header><div className="sheet-body">{children}</div></section>;
}
export function Files({ onFiles, children, className = 'button', accept = 'video/*,audio/*,image/*' }: { onFiles: (f: File[]) => void; children: ReactNode; className?: string; accept?: string }) {
  return <label className={className}>{children}<input type="file" multiple accept={accept} onChange={(e) => { const f = [...(e.target.files ?? [])]; e.target.value = ''; if (f.length) onFiles(f); }} /></label>;
}
export function Working({ text, onStop }: { text: string; onStop: () => void }) {
  return <div className="working" role="status"><i /><div><b>{text}</b><span>Keep this screen open. It can take a few minutes</span></div><div className="pair">{/^(Listening|Loading the speech|Watching your clips)/.test(text) && <button className="button quiet" onClick={() => { skipListening(); skipWatching(); }}>Skip</button>}<button className="button quiet" onClick={onStop}>Stop</button></div></div>;
}

export const uidSkill = () => `skill-${uid()}`;
