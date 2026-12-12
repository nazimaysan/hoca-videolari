// ---------- motion helpers ----------
const ss = x => x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x);
const cl = x => Math.max(0, Math.min(1, x));
const lerp = (a, b, k) => a + (b - a) * k;
const L3 = (a, b, k) => new V3(lerp(a[0], b[0], k), lerp(a[1], b[1], k), lerp(a[2], b[2], k));
const DEF = { yaw: 0, pitch: 0.1, zoom: 1, fov: 35, roll: 0 };
function mv(box, k, a, b = {}, hand = 0) {
  const q = ss(k), o = {};
  for (const key in DEF) { const va = a[key] ?? DEF[key], vb = b[key] ?? va; o[key] = va + (vb - va) * q; }
  if (hand) { o.yaw += Math.sin(T * 1.3) * 0.025 * hand; o.pitch += Math.sin(T * 1.7 + 1) * 0.018 * hand; }
  return fit(box, o);
}
const lerpBox = (a, b, k) => new THREE.Box3(a.min.clone().lerp(b.min, k), a.max.clone().lerp(b.max, k));
function shk(c, amp) { if (amp > 0) c.pos.add(new V3((hash(T * 97.3) - 0.5) * amp, (hash(T * 89.1 + 3) - 0.5) * amp, (hash(T * 83.7 + 7) - 0.5) * amp)); return c; }
const envAt = t => ENV[Math.min(ENV.length - 1, Math.max(0, Math.round(t * 30)))];
const talk = t => { const e = envAt(t); return e > 0.42 ? 'talk' : e > 0.14 ? 'o' : 'flat'; };
const pop = k => 1 + 0.45 * (1 - ss(k * 7));
function confettiFall(seed, t, n = 90) { const g = octx, cols = ['#ff4fa3', '#ffd21f', '#34c3ff', '#6ee06e', '#ff8a30']; for (let i = 0; i < n; i++) { const sp = 90 + hash(i + seed + 7) * 160; const y = (hash(i + seed + 50) * H * 0.7 + t * sp) % (H * 0.7); const x = hash(i + seed) * W + Math.sin(t * 2 + i) * 14; g.save(); g.translate(x, y); g.rotate(hash(i + seed + 99) * 6 + t * (2 + hash(i) * 4)); g.fillStyle = cols[i % 5]; g.fillRect(-7, -4, 14, 8); g.restore(); } }
function dust(t, n = 40) { const g = octx; for (let i = 0; i < n; i++) { const x = (hash(i + 600) * W + t * (30 + hash(i + 601) * 60)) % W; const y = H * 0.1 + hash(i + 602) * H * 0.55 + Math.sin(t * 1.5 + i) * 20; g.fillStyle = `rgba(255,220,180,${0.25 + hash(i + 603) * 0.4})`; g.beginPath(); g.arc(x, y, 2 + hash(i + 604) * 4, 0, 2 * PI); g.fill(); } }
const walk = (t, amp = 0.6, f = 9) => ({ lL: Math.sin(t * f) * amp, lR: -Math.sin(t * f) * amp, aLx: -Math.sin(t * f) * amp * 0.8, aRx: Math.sin(t * f) * amp * 0.8 });

