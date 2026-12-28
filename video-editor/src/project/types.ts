/** Loudness as digits 0 to 9, one per step. Times are seconds in the file. */
export interface Sounding { step: number; levels: string; loud: number[]; pauses: [number, number][]; voice: boolean }
/** What Claude saw in one stretch of a clip. good runs from 1 to 5, x and y say where the subject is. */
export interface Scene { from: number; to: number; what: string; good: number; x: number; y: number }
export interface Word { text: string; start: number; end: number }
export type MediaKind = 'video' | 'image' | 'audio';
export interface Media {
  id: string; name: string; kind: MediaKind; duration: number; width: number; height: number; hasAudio: boolean;
  /** Song analysis, filled for audio files. */
  bpm?: number; beats?: number[]; drops?: number[];
  /** Seconds in the clip where a lot moves, filled for video files. */
  moments?: number[];
  /** What is said in the file, in file time. */
  words?: Word[]; lang?: 'tr' | 'en'; sound?: Sounding;
  /** Claude's notes from watching the clip. */
  scenes?: Scene[];
}
export const TRANSITIONS = ['cut', 'fade', 'flash', 'whip', 'zoom', 'spin', 'slide', 'glitch'] as const;
/** How the speed changes inside one shot. */
export const RAMPS = ['none', 'fast-slow', 'slow-fast', 'fast-slow-fast'] as const;
export const EFFECTS = ['none', 'pulse', 'mono', 'split', 'bars'] as const;
export const ANIMS = ['none', 'pop', 'rise', 'type', 'slam', 'words', 'shake'] as const;
export const FONTS = ['Inter', 'Anton', 'Bebas Neue', 'Montserrat', 'Poppins', 'Playfair Display'] as const;
export const SFX = ['whoosh', 'whoosh-deep', 'impact', 'boom', 'riser', 'click', 'pop', 'notification', 'shutter', 'crowd', 'typing', 'glitch'] as const;
export const TEMPLATES = ['phone', 'title', 'score', 'player', 'counter'] as const;
export type Transition = (typeof TRANSITIONS)[number];
export type Ramp = (typeof RAMPS)[number];
export type Effect = (typeof EFFECTS)[number];
export type Anim = (typeof ANIMS)[number];
export type Font = (typeof FONTS)[number];
export type Sfx = (typeof SFX)[number];
export type Template = (typeof TEMPLATES)[number];

/** One piece of the main track. Shots play back to back. mediaId null is a plain colour. */
export interface Shot {
  id: string; mediaId: string | null; bg: string; in: number; dur: number; speed: number;
  zoomFrom: number; zoomTo: number; focusX: number; focusY: number; shake: number;
  transition: Transition; volume: number; ramp: Ramp; effect: Effect;
}
export interface TextLayer {
  id: string; kind: 'text'; start: number; dur: number; text: string; font: Font; size: number;
  color: string; outline: string | null; x: number; y: number; anim: Anim;
}
export interface MotionLayer {
  id: string; kind: 'motion'; start: number; dur: number; name: string;
  template: Template | null; code: string; params: Record<string, string>;
}
export type Layer = TextLayer | MotionLayer;
export interface Sound {
  id: string; mediaId: string | null; sfx: Sfx | null; start: number; in: number; dur: number;
  volume: number; role: 'music' | 'voice' | 'sfx';
}
export interface Grade { contrast: number; saturation: number; brightness: number }
export interface Captions {
  show: boolean; font: Font; size: number; y: number; color: string; active: string;
  outline: string | null; box: string | null; upper: boolean; words: number; pop: boolean;
}
export interface Project {
  id: string; name: string; prompt: string; updated: number; width: number; height: number; fps: number;
  media: Media[]; shots: Shot[]; layers: Layer[]; sounds: Sound[]; grade: Grade; captions?: Captions | null;
}
