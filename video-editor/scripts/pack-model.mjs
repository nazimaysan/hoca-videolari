// Prepares the speech model for the page: node scripts/pack-model.mjs <downloaded model folder> <fast or accurate>
// Files come from huggingface.co/onnx-community/whisper-base_timestamped (fast) and whisper-small_timestamped (accurate). Published files are limited to 32 MB each.
import { mkdirSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { speedUp } from './speed-up-decoder.mjs';
const [from, name] = process.argv.slice(2), to = join('public/models', name), PART = 24e6, parts = {};
rmSync(join(to, 'whisper'), { recursive: true, force: true });
for (const f of readdirSync(from, { recursive: true })) {
  const src = join(from, f), out = join(to, 'whisper', f); if (statSync(src).isDirectory()) continue;
  let data = readFileSync(src); if (f.includes('decoder')) data = speedUp(data).file; mkdirSync(dirname(out), { recursive: true });
  if (!f.endsWith('.onnx')) { writeFileSync(out, data); continue; }
  const n = Math.ceil(data.length / PART); parts[`whisper/${f}`] = { size: data.length, parts: n };
  for (let i = 0; i < n; i++) writeFileSync(`${out}.${i}.bin`, data.subarray(i * PART, (i + 1) * PART));
}
writeFileSync(join(to, 'parts.json'), JSON.stringify(parts));
