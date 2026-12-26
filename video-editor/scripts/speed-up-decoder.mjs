// The quantized Whisper decoder unpacks its whole vocabulary table (over 100 MB) for every word it writes, then multiplies with it.
// This swaps that pair of steps, DequantizeLinear + MatMul, for one that multiplies with the packed table directly.
// It edits the ONNX file as plain protobuf, so no extra package is needed.
const dec = new TextDecoder(), enc = new TextEncoder();
const num = (b, p) => { let v = 0, s = 1, x; do { x = b[p++]; v += (x & 127) * s; s *= 128; } while (x & 128); return [v, p]; };
const put = (v) => { const o = []; do { const x = v % 128; v = Math.floor(v / 128); o.push(v ? x | 128 : x); } while (v); return Buffer.from(o); };
const read = (b) => { const l = []; for (let p = 0; p < b.length; ) { let t; const from = p; [t, p] = num(b, p); const f = t >> 3, w = t & 7; if (w === 2) { let n; [n, p] = num(b, p); l.push({ f, v: b.subarray(p, p + n) }); p += n; } else { if (w === 0) [, p] = num(b, p); else p += w === 1 ? 8 : 4; l.push({ f, raw: b.subarray(from, p) }); } } return l; };
const write = (l) => Buffer.concat(l.flatMap((x) => (x.raw ? [x.raw] : [put(x.f * 8 + 2), put(x.v.length), x.v])));
const text = (l, f) => l.filter((x) => x.f === f).map((x) => dec.decode(x.v)), bytes = (s) => enc.encode(s);
const node = (op, ins, outs, name, domain) => ({ f: 1, v: write([...ins.map((v) => ({ f: 1, v: bytes(v) })), ...outs.map((v) => ({ f: 2, v: bytes(v) })), { f: 3, v: bytes(name) }, { f: 4, v: bytes(op) }, { f: 7, v: bytes(domain) }]) });
export function speedUp(file) {
  const model = read(file), at = model.findIndex((x) => x.f === 7), main = read(model[at].v), OUT = 'firstcut_last_hidden_state'; let table = null, swapped = 0;
  // Each branch now returns what went into the multiplication. The multiplication itself moves behind the branches, where the table is prepared once.
  const branch = (buf) => {
    const g = read(buf); let from = '', to = '', wide = '', packed = '';
    for (const x of g) if (x.f === 1) { const l = read(x.v), [q, ...rest] = text(l, 1), o = text(l, 2)[0]; if (text(l, 4)[0] === 'Transpose' && /embed_tokens/.test(q)) { packed = o; table = [q]; } else if (text(l, 4)[0] === 'DequantizeLinear' && q === packed && packed) { wide = o; table.push(...rest); } }
    const kept = g.filter((x) => { if (x.f !== 1) return true; const l = read(x.v), [a, b] = text(l, 1), o = text(l, 2)[0]; if (o === packed || o === wide) return false; if (!wide || text(l, 4)[0] !== 'MatMul' || b !== wide) return true; from = a; to = text(l, 2)[0]; swapped++; return false; });
    return write(kept.map((x) => { if (x.f !== 12) return x; const l = read(x.v); return text(l, 1)[0] === to ? { f: 12, v: write([{ f: 1, v: bytes(from) }, { f: 2, v: write([{ f: 1, v: Buffer.from([8, 1]) }]) }]) } : x; }));
  };
  let logits = '';
  const next = main.flatMap((x) => {
    if (x.f !== 1) return [x]; const l = read(x.v), op = text(l, 4)[0]; if (op !== 'If') return [x];
    const outs = l.filter((y) => y.f === 2); logits = dec.decode(outs[0].v); outs[0].v = bytes(OUT);
    const made = l.map((y) => (y.f !== 5 ? y : { f: 5, v: write(read(y.v).map((g) => (g.f === 6 ? { f: 6, v: branch(g.v) } : g))) }));
    if (!table) return [x];
    return [{ f: 1, v: write(made) }, node('Transpose', [table[0]], ['firstcut_table'], 'firstcut_table', ''), node('DynamicQuantizeMatMul', [OUT, 'firstcut_table', ...table.slice(1)], [logits], 'firstcut_logits', 'com.microsoft')];
  });
  if (swapped !== 2 || logits !== 'logits') throw new Error('This decoder is not built the way this script expects');
  const out = model.map((x, i) => (i === at ? { f: 7, v: write(next) } : x));
  if (!model.some((x) => x.f === 8 && text(read(x.v), 1)[0] === 'com.microsoft')) out.push({ f: 8, v: write([{ f: 1, v: bytes('com.microsoft') }, { raw: Buffer.from([16, 1]) }]) });
  return { file: write(out), swapped };
}
