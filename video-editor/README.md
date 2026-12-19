# Hoca Studio — AI video editor (browser / tablet)

Open `index.html` from any static web server (it is published as a private Claude artifact).

## What it does
- Multi-track timeline (Overlay, Video 1, Audio 1, Captions): move, trim, split, duplicate, snap, zoom, undo/redo, lock/mute.
- Inspector: position, scale, rotate, flip, fit/fill, opacity, speed, volume, colour grade, transitions, keyframes.
- **Free on-device AI** (MediaPipe selfie-multiclass model, runs in the browser):
  - Background: blur, colour, image, video or transparent.
  - Clothes: recolour or pattern the clothes.
  - Objects behind the person (Overlay item with "Behind person").
- **Style Lab**: give example edits; it measures shot lengths, beat sync, flashes/fades and the colour grade,
  and (optionally) Claude looks at frames for caption style and feel. The result is a reusable style.
  "Make a video" cuts your clips in that style (beat-synced when the style is and music is given).
- Captions (8 styles incl. word-by-word), text, stickers.
- Export: real-time recording to MP4 (WebM where the browser can't record MP4).
- AI Pro (optional, paid by the user's Kling credits): full generative edits through the Kling connector.

## Files
- `js/state.js` project model, undo, IndexedDB saving
- `js/engine.js` playback clock, audio graph, compositor
- `js/segment.js` MediaPipe wrapper
- `js/draw.js` captions, text, shapes
- `js/timeline.js`, `js/inspector.js`, `js/app.js` UI
- `js/stylelab.js` style measuring + auto edit
- `js/export.js` recording
- `vendor/` MediaPipe tasks-vision 0.10.21 + model (Apache-2.0), Lucide icons 0.460.0 (ISC)
