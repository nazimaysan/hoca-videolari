const faceTo = (x, z, cx, cz) => Math.atan2(cx - x, cz - z);
const POS = [[-2.4, 0.6, 0.5], [2.6, 0.2, -0.6], [-0.4, -2.0, 0.1], [-3.6, 3.0, 0.6], [3.4, 3.2, -0.5]];
function wide(k, t, withKey) {
  put(guy, 0.2, 0, 3.4, 0); guy.pose({ hx: 0.35 }); guy.face({ eyes: 'half', mouth: 'flat' });
  if (withKey) { put(gift, 0.2, 2.3, 3.7, 0, 0.3); gift.userData.glow.visible = true; gift.userData.lid.visible = false; }
  POS.forEach(([x, z, r], i) => { const e = EX[i]; put(e, x, i === 0 ? 1.0 + Math.sin(t * 3) * 0.2 : 0, z, r); e.face({ eyes: 'happy', mouth: 'grin' }); e.pose(i === 0 ? { aLx: -2.8, aRx: -0.4 } : i === 1 ? { aLx: -2.6, aRx: -2.6 } : { aRz: 0.3 }); });
  return { cam: mv(ptsBox([[-4.8, 4.5, -3.5], [4.8, 4.5, -3.5], [-3.5, 0, 5], [3.5, 0, 5]]), k, { yaw: 0.0, pitch: 0.8, zoom: 1.1, fov: 42 }, { yaw: 0.2, pitch: 0.4, zoom: 1.0 }) };
}
shot(0.00, 3.77, (u, t, k) => wide(k, t, false));
shot(3.77, 4.83, (u, t, k) => { mood('day'); const q = ss(k); const e = EX[0]; put(e, lerp(-2, 2, q), lerp(0.4, 3.2, q), 0.6, 0.5); e.pose({ aLx: -3.0, aRx: -3.0, lL: 0.5, lR: -0.2 }); e.face({ eyes: 'wide', mouth: 'laugh' });
  return { cam: mv(ptsBox([[-3, 0, -1], [3.2, 4.6, 2.2]]), k, { yaw: -0.2, pitch: -0.15, zoom: 1.0, fov: 46 }, { yaw: 0.3, pitch: 0.05 }), fx: () => speed(0.5) }; });
shot(4.83, 5.84, (u, t, k) => { const e = EX[1]; put(e, 0, 0, 0, 0); e.pose({ aLx: -3.0, aRx: -3.0, aLz: 0.2, aRz: -0.2, hx: -0.2 }); e.face({ eyes: 'happy', mouth: 'grin' }); put(gift, 0, 4.0 + Math.sin(t * 6) * 0.05, 0, t, 2.2);
  return { cam: mv(ptsBox([[-1.8, 0, -1], [1.8, 6.4, 1.6]]), k, { yaw: -0.4, pitch: -0.3, zoom: 1.0, fov: 40 }, { yaw: 0.3, pitch: -0.15 }) }; });
shot(5.84, 7.22, (u, t, k) => { const e = EX[2]; put(e, 0, 0, 0, 0); e.pose({ aRx: -1.6, aLz: 0.2 }); e.face({ eyes: 'wide', mouth: 'open', brow: 'angry' }); const f = k > 0.45 && k < 0.7;
  return { cam: shk(mv(boxOf([e]).expandByScalar(0.6), k, { yaw: 0.4, pitch: 0.0, zoom: 1.1, fov: 36 }, { yaw: -0.3, pitch: 0.1 }), f ? 0.25 : 0.03), fx: () => { if (f) { flash(0.55); shakeLines(); } if (k > 0.5) impact('ZAP!', W * 0.5, 230, 110 * pop(k - 0.5), '#ffe14a', -0.08); } }; });
shot(7.22, 9.10, (u, t, k) => { put(guy, 0, 0, 0, 0); guy.pose({ hx: 0.15, aLz: 0.35, aRz: 0.35, aLx: -0.2, aRx: -0.2 }); guy.face({ eyes: 'half', mouth: 'flat', brow: 'flat' });
  put(EX[3], -2.2, 0, -2.0, 0.6); EX[3].face({ eyes: 'happy', mouth: 'smile' });
  return { cam: mv(headBox(guy), k, { yaw: 0.1, pitch: 0.1, zoom: 1.25, fov: 30 }, { yaw: -0.15, pitch: 0.05, zoom: 1.05 }, 1) }; });
shot(9.10, 10.18, (u, t, k) => { put(guy, 0, 0, 0, 0); guy.pose({ hx: 0.45 }); guy.face({ eyes: 'half', mouth: 'frown', sweat: true });
  [[-2.6, 1.6, 0.9], [2.6, 1.8, -0.9], [-2.2, -1.8, 0.6], [2.4, -1.8, -0.6], [0, 3.6, 3.14]].forEach(([x, z, r], i) => { const e = EX[i]; put(e, x, 0, z, r); e.face({ eyes: 'happy', mouth: 'laugh' }); e.pose({ tx: -0.25, hx: -0.3, aLx: -0.4, aRx: -0.4, y: Math.abs(Math.sin(t * 10 + i)) * 0.1 }); });
  return { cam: mv(ptsBox([[-3.4, 0, -2.5], [3.4, 3.6, 3.8]]), k, { yaw: 0.0, pitch: 1.0, zoom: 1.0, fov: 44 }, { yaw: 0.5, pitch: 1.2, roll: 0.15 }) }; });
shot(10.18, 12.03, (u, t, k) => { put(mayor, 0, 0, 0, 0); mayor.pose({ aLx: -2.8, aRx: -2.8, hx: -0.2 }); mayor.face({ eyes: 'wide', mouth: 'o', brow: 'up', sweat: true });
  put(gift, 0.9, 2.7 - Math.max(0, k - 0.55) * 4, 0.5, 0, 0.3); gift.userData.glow.visible = true; gift.userData.lid.visible = false;
  return { cam: mv(ptsBox([[-1.4, 0, -1], [1.6, 3.6, 1.6]]), k, { yaw: 0.25, pitch: 0.05, zoom: 1.0, fov: 38 }, { yaw: -0.2, pitch: 0.1, zoom: 1.1 }) }; });
shot(12.03, 13.78, (u, t, k) => { mood('atk');
  for (let i = 0; i < 5; i++) { const a = i / 5 * 2 * PI + t * 1.4, r = 2.0 + (i % 3) * 1.4; const e = EX[i]; put(e, Math.sin(a) * r, 0, 1 + Math.cos(a) * r, a + 1.6); e.pose({ ...walk(t + i, 0.8, 13), tx: 0.4 }); e.face({ eyes: 'wide', mouth: 'open', brow: 'sad' }); }
  return { cam: mv(ptsBox([[-5, 0, -3.5], [5, 3, 6.5]]), k, { yaw: 0.1, pitch: 1.3, roll: 0.2, fov: 38 }, { yaw: 0.4, roll: 0.5 }) }; });
shot(13.78, 14.52, (u, t, k) => { mood('atk'); put(EX[1], -1.2, 0, 0, 0.5); EX[1].pose({ aLx: -0.2, aRx: -0.2, hx: 0.4 }); EX[1].face({ eyes: 'sad', mouth: 'frown' }); put(EX[2], 1.2, 0, 0, -0.5); EX[2].pose({ hx: 0.4 }); EX[2].face({ eyes: 'sad', mouth: 'frown' });
  return { cam: mv(ptsBox([[-2.4, 0, -1], [2.4, 3.4, 1.4]]), k, { yaw: 0.0, pitch: -0.1, zoom: 1.0, fov: 44 }, { yaw: 0.1, pitch: 0.0 }) }; });
shot(14.52, 16.69, (u, t, k) => { mood('day'); const wz = lerp(7.5, 3.4, ss(k)); put(guy, 0, 0, wz, PI); guy.pose({ ...walk(t, 0.45, 9) }); guy.face({ eyes: 'closed', mouth: 'smile' });
  return { cam: mv(ptsBox([[-1.6, 0, wz - 0.8], [1.6, 3.4, wz + 6]]), k, { yaw: 0.25, pitch: 0.25, zoom: 1.0, fov: 44 }, { yaw: -0.25, pitch: 0.2 }), fx: () => dust(t) }; });
shot(16.69, 17.78, (u, t, k) => { mood('gold'); put(guy, -1.4, 0, 0.6, 0.5); guy.pose({ aRx: -1.2, hx: 0.3 }); guy.face({ eyes: 'happy', mouth: 'bigsmile' }); put(gift, 0.5, 0.5, 0.9, t * 2, 0.32); gift.userData.glow.visible = true; gift.userData.glow.material.opacity = 0.3 + 0.2 * Math.sin(t * 12); gift.userData.lid.visible = false;
  return { cam: mv(ptsBox([[-2.4, 0, -0.4], [1.4, 2.8, 1.8]]), k, { yaw: 0.2, pitch: 0.1, zoom: 1.0, fov: 34 }, { yaw: -0.1, pitch: 0.2, zoom: 1.15 }), fx: () => confettiFall(3, t - 16.69, 40) }; });
shot(17.78, 19.74, (u, t, k) => { mood('gold'); put(guy, 0, 0, 0, 0); guy.pose({ aLx: 0, hx: -0.1 }); guy.face({ eyes: 'happy', mouth: 'smile' });
  const q = [EX[0], EX[1], EX[2], EX[3], EX[4], mayor]; q.forEach((e, i) => { put(e, 0.3 * (i % 2 ? 1 : -1), 0, 2.6 + i * 1.5, PI); e.pose({ aRz: 0.1 }); e.face({ eyes: 'happy', mouth: 'smile' }); });
  return { cam: mv(ptsBox([[-2, 0, -1], [2, 3.4, 11]]), k, { yaw: 0.9, pitch: 0.25, zoom: 1.0, fov: 44 }, { yaw: 0.45, pitch: 0.35 }) }; });
shot(19.74, 22.74, (u, t, k) => { mood('day'); return wide(k, t, false); });
shot(22.74, 24.45, (u, t, k) => { mood('gold'); put(guy, 0, 0, 0, 0); guy.pose({ aLx: -2.6, aRx: -2.6, hx: -0.15 }); guy.face({ eyes: 'happy', mouth: 'bigsmile' }); put(gift, 0.2, 3.9, 0.2, t * 2, 0.35); gift.userData.glow.visible = true; gift.userData.lid.visible = false;
  return { cam: mv(ptsBox([[-1.6, 0, -1], [1.6, 4.4, 1.6]]), k, { yaw: 0.0, pitch: -0.35, zoom: 1.0, fov: 40 }, { yaw: 0.0, pitch: -0.1, zoom: 1.1 }), fx: () => confettiFall(5, t - 22.74, 50) }; });
