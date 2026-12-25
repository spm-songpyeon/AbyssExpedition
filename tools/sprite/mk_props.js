// 1막 거미굴 소품 그림 (1점 = 화면 2px, 바닥·벽 그림과 같은 굵기). node tools/sprite/mk_props.js → art/field/cave/*.png
const path = require('path'), png = require('./png.js'), D = path.join(__dirname, '../../art/field/cave/');
const cl = (v, a, b) => Math.max(a, Math.min(b, v || 0)), mix = (a, b, t) => a + (b - a) * t;
const H = (x, y, s = 0) => { let h = (Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)) >>> 0; h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const RAMP = { rock: ['#2b282b', '#423d3f', '#5a5452', '#77706b', '#989088'], egg: ['#3d3a34', '#6d6757', '#9c947b', '#c6bfa2', '#ebe6cf'], silk: ['#4a484a', '#74716f', '#9d9a95', '#c3c0b8', '#e6e3da'], bone: ['#3f382f', '#6f6453', '#a39679', '#cfc3a3', '#eee6cd'],
  glow: ['#123744', '#1c6d7d', '#2fb1bb', '#7fe8e4', '#dcfffa'], stem: ['#2a3034', '#566066', '#8d9a9c', '#c0cbc9', '#e8f0ec'], vio: ['#2a1640', '#4c2a78', '#7c4bb8', '#b487ea', '#ecd9ff'], hole: ['#050406', '#0a080c', '#121015', '#1c191f', '#2a262c'], spi: ['#0d0b0e', '#1c181d', '#2f2830', '#473d47', '#6b5e69'] };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
function cv(w, h) {
  const px = new Float32Array(w * h * 4), o = { w, h, px };
  o.set = (x, y, c, a = 1) => { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= w || y >= h) return; const i = (y * w + x) * 4, A = px[i + 3]; const na = a + A * (1 - a); for (let k = 0; k < 3; k++) px[i + k] = (c[k] * a + px[i + k] * A * (1 - a)) / (na || 1); px[i + 3] = na; };
  const tone = (r, t) => hex(RAMP[r][cl(Math.floor(t * 5), 0, 4)]);
  // 공 모양: 왼쪽 위에서 빛
  o.ball = (cx, cy, rx, ry, r, q = {}) => { for (let y = Math.floor(cy - ry); y <= cy + ry; y++) for (let x = Math.floor(cx - rx); x <= cx + rx; x++) { const u = (x - cx) / rx, v = (y - cy) / ry, d = u * u + v * v; if (d > 1) continue; const z = Math.sqrt(1 - d); let t = 0.12 + 0.88 * cl(-u * 0.42 - v * 0.62 + z * 0.62, 0, 1); if (q.f) t = q.f(t, u, v, x, y); if (d > 0.8 && u + v > 0.2) t -= 0.14; o.set(x, y, tone(r, t + (q.b || 0))); } };
  o.line = (x0, y0, x1, y1, r, t, a = 1, sag = 0) => { const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1)); for (let i = 0; i <= n; i++) { const k = i / n; o.set(mix(x0, x1, k), mix(y0, y1, k) + sag * 4 * k * (1 - k), tone(r, t), a); } };
  o.poly = (pts, r, fn) => { let y0 = 1e9, y1 = -1e9; pts.forEach(p => { y0 = Math.min(y0, p[1]); y1 = Math.max(y1, p[1]); }); for (let y = Math.ceil(y0); y <= y1; y++) for (let x = 0; x < w; x++) { let c = false; for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) { const a = pts[i], b = pts[j]; if ((a[1] > y) !== (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) c = !c; } if (c) o.set(x, y, tone(r, fn(x, y))); } };
  // 바깥 테두리 (어두운 한 점)
  o.edge = (c = '#141114') => { const s = px.slice(), A = (x, y) => x < 0 || y < 0 || x >= w || y >= h ? 0 : s[(y * w + x) * 4 + 3]; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (A(x, y) < 0.9 && (A(x - 1, y) >= 0.9 || A(x + 1, y) >= 0.9 || A(x, y - 1) >= 0.9 || A(x, y + 1) >= 0.9)) { const i = (y * w + x) * 4; px[i + 3] = 0; o.set(x, y, hex(c)); } };
  o.shade = (cx, cy, rx, ry, a) => { for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; if (d < 1 && px[(y * w + x) * 4 + 3] < 0.05) o.set(x, y, [8, 6, 9], a * (d < 0.6 ? 1 : 0.55)); } };
  o.save = n => { const b = Buffer.alloc(w * h * 4); for (let i = 0; i < w * h; i++) { for (let k = 0; k < 3; k++) b[i * 4 + k] = cl(Math.round(px[i * 4 + k]), 0, 255); b[i * 4 + 3] = cl(Math.round(px[i * 4 + 3] * 255), 0, 255); } png.write(D + n + '.png', { w, h, px: b }); console.log(n, w, h); };
  return o;
}
const silkOn = (o, n, s, x0, y0, x1, y1, a = 0.75) => { for (let i = 0; i < n; i++) o.line(mix(x0, x1, H(i, 1, s)), mix(y0, y1, H(i, 2, s)), mix(x0, x1, H(i, 3, s)), mix(y0, y1, H(i, 4, s)), 'silk', 0.7 + H(i, 5, s) * 0.3, a, 1); };

{ // 알주머니 무더기
  const o = cv(50, 36), L = [[14, 17, 8, 9], [27, 13, 9, 10], [38, 19, 7, 8], [8, 25, 6, 7], [20, 25, 8, 8], [32, 26, 8, 8], [43, 28, 5, 6], [13, 30, 4, 4]];
  L.forEach(([x, y, a, b], i) => o.ball(x, y, a, b, 'egg', { f: (t, u, v, X, Y) => t * 0.94 + (H(X, Y, 3) > 0.88 ? -0.14 : 0) + (Math.hypot(u - 0.15, v - 0.2) < 0.45 ? -0.13 : 0) - (i === 5 ? 0.04 : 0) }));
  o.edge('#1d1a18'); [[0, 34, 14, 20], [49, 33, 36, 21], [4, 35, 26, 26], [46, 35, 28, 27], [25, 35, 20, 24]].forEach(p => o.line(p[0], p[1], p[2], p[3], 'silk', 0.8, 0.7)); silkOn(o, 7, 5, 6, 12, 44, 32, 0.45); o.shade(25, 31, 25, 5, 0.42); o.save('eggs');
}
{ // 터진 알 + 새끼 거미
  const o = cv(40, 26); o.ball(12, 14, 8, 9, 'egg'); o.ball(25, 17, 7, 7, 'egg', { b: -0.06 });
  o.ball(13, 10, 5, 4, 'hole'); [[8, 8], [10, 6], [15, 6], [18, 9]].forEach(([x, y]) => o.line(x, y, x + (x - 13) * 0.4, y - 3, 'egg', 0.9)); o.edge('#1d1a18');
  [[33, 20], [20, 23], [5, 23]].forEach(([x, y]) => { o.ball(x, y, 1.6, 1.3, 'spi', { b: 0.1 }); [-1, 1].forEach(q => { o.line(x, y, x + q * 4, y - 2, 'spi', 0.2); o.line(x, y, x + q * 4, y + 2, 'spi', 0.2); }); }); silkOn(o, 5, 9, 3, 10, 34, 24, 0.5); o.shade(18, 22, 18, 4, 0.4); o.save('eggs_b');
}
const wrap = (o, cx, cy, rx, ry, rot) => { for (let y = 0; y < o.h; y++) for (let x = 0; x < o.w; x++) { const dx = x - cx, dy = y - cy, u = (dx * Math.cos(rot) + dy * Math.sin(rot)) / rx, v = (-dx * Math.sin(rot) + dy * Math.cos(rot)) / ry, k = 1 - 0.28 * cl(v * 1.1, -0.2, 1); if (Math.abs(v) > 1 || Math.abs(u) > Math.sqrt(1 - v * v) * k) continue; const e = Math.abs(u) / (Math.sqrt(1 - v * v) * k); let t = 0.34 + 0.5 * cl(0.55 - (dx / rx) * 0.5 - (dy / ry) * 0.18, 0, 1) - e * e * 0.22; const b = ((v * ry + u * 2.4) % 4 + 4) % 4, b2 = ((v * ry - u * 3.1) % 7 + 7) % 7; if (b < 1) t -= 0.2; else if (b < 2) t += 0.1; if (b2 < 1) t += 0.16; o.set(x, y, hex(RAMP.silk[cl(Math.floor(t * 5), 0, 4)])); } };
{ // 벽에 매달린 고치
  const o = cv(26, 56); wrap(o, 13, 34, 8.5, 17, 0); o.edge('#201d1f'); o.line(13, 0, 13, 18, 'silk', 0.9, 0.9); o.line(4, 0, 11, 20, 'silk', 0.7, 0.6); o.line(23, 0, 15, 20, 'silk', 0.7, 0.6); o.line(1, 26, 7, 30, 'silk', 0.7, 0.6); o.line(25, 24, 19, 29, 'silk', 0.7, 0.6); o.line(0, 48, 8, 44, 'silk', 0.7, 0.5); o.save('cocoon');
}
{ // 바닥에 누운 고치 (칼자루가 삐져나와 있어요)
  const o = cv(56, 28); wrap(o, 27, 16, 8, 19, 1.36); o.line(40, 13, 52, 7, 'bone', 0.5); o.line(40, 14, 52, 8, 'bone', 0.3); o.line(47, 6, 50, 12, 'bone', 0.75); o.line(48, 6, 51, 12, 'bone', 0.5); o.ball(53, 7, 1.6, 1.6, 'bone'); o.edge('#201d1f'); o.line(0, 25, 12, 18, 'silk', 0.8, 0.7); o.line(2, 14, 13, 16, 'silk', 0.7, 0.6); o.line(24, 27, 22, 20, 'silk', 0.7, 0.6); o.shade(28, 22, 26, 5, 0.42); o.save('victim');
}
{ // 벽에 친 큰 거미줄 + 거미
  const o = cv(82, 54), cx = 42, cy = 25, n = 13, ray = []; for (let i = 0; i < n; i++) { const an = (i + (H(i, 1, 2) - 0.5) * 0.4) / n * 6.283, l = 25 + H(i, 2, 2) * 17; const c = Math.cos(an), s = Math.sin(an) * 0.72; ray.push([c, s, l]); o.line(cx, cy, cx + c * l, cy + s * l, 'silk', 0.95, 0.85); }
  for (let r = 5, m = 0; r < 36; r += 3.2 + m * 0.35, m++) for (let i = 0; i < n; i++) { const p = ray[i], q = ray[(i + 1) % n]; if (r > p[2] * 0.95 || r > q[2] * 0.95 || H(i, m, 9) < 0.1) continue; const x0 = cx + p[0] * r, y0 = cy + p[1] * r, x1 = cx + q[0] * r, y1 = cy + q[1] * r, k = 0.13; const N = 8; for (let z = 0; z <= N * 2; z++) { const t = z / N / 2, g = 4 * t * (1 - t) * k; o.set(mix(x0, x1, t) + (cx - (x0 + x1) / 2) * g, mix(y0, y1, t) + (cy - (y0 + y1) / 2) * g, hex(RAMP.silk[3]), 0.75 - r / 90); } }
  o.save('web');   // 거미 없는 것 (보스방 문을 막는 데 써요)
  const sx = 35, sy = 18; [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([a, b], i) => { o.line(sx, sy, sx + a * 6, sy + b * 3 - 1, 'spi', 0.1); o.line(sx + a * 6, sy + b * 3 - 1, sx + a * 8, sy + b * 7, 'spi', 0.1); o.line(sx, sy, sx + a * 7, sy + b, 'spi', 0.1); o.line(sx + a * 7, sy + b, sx + a * 10, sy + b * 4, 'spi', 0.1); }); o.ball(sx, sy - 3, 4, 4.4, 'spi'); o.ball(sx, sy + 2, 2.6, 2.4, 'spi', { b: 0.08 }); o.set(sx - 1, sy + 3, [220, 60, 50]); o.set(sx + 1, sy + 3, [220, 60, 50]); o.save('bigweb');
}
{ // 거미 구멍: 벽 밑동의 어두운 굴 + 거미줄 깔때기 + 안쪽의 눈
  const o = cv(64, 48); for (let y = 0; y < 48; y++) for (let x = 0; x < 64; x++) { const u = (x - 32) / 22, v = (y - 47) / 39, an = Math.atan2(v, u), e = 1 + (H(Math.floor(an * 5), 3, 4) - 0.5) * 0.16, d = Math.hypot(u, v) / e; if (d < 1) o.set(x, y, hex(RAMP.hole[cl(Math.floor((d - 0.45) * 7), 0, 4)])); else if (d < 1.3) { const f = (H(Math.floor(an * 6.5), 1, 7) * 0.5 + 0.25) + (v < -0.5 ? 0.2 : 0) + (u < 0 ? 0.1 : -0.1); o.set(x, y, hex(RAMP.rock[cl(Math.floor(f * 5), 0, 4)])); } }
  o.edge('#141114'); for (let i = 1; i < 12; i++) { const an = Math.PI + i / 12 * Math.PI, R = 1.12 + H(i, 1, 1) * 0.3, r = 0.34 + H(i, 2, 1) * 0.3; o.line(32 + Math.cos(an) * 22 * R, 47 + Math.sin(an) * 39 * R, 32 + Math.cos(an) * 22 * r, 47 + Math.sin(an) * 39 * r, 'silk', 0.75, 0.6); }
  for (let m = 0; m < 4; m++) for (let i = 0; i < 12; i++) { if (H(i, m, 6) < 0.22) continue; const a = Math.PI + i / 12 * Math.PI, b = Math.PI + (i + 1) / 12 * Math.PI, r = 0.62 + m * 0.15; o.line(32 + Math.cos(a) * 22 * r, 47 + Math.sin(a) * 39 * r, 32 + Math.cos(b) * 22 * r, 47 + Math.sin(b) * 39 * r, 'silk', 0.7, 0.5, 1); }
  [[28, 33], [35, 33], [30, 30], [33, 30], [26, 35], [37, 35]].forEach(([x, y], i) => { o.set(x, y, i < 2 ? [255, 84, 66] : [190, 44, 48]); if (i < 2) o.set(x + (i ? 1 : -1), y, [200, 50, 44]); }); o.save('burrow');
}
const skull = (o, x, y, k = 1) => { o.ball(x, y, 5 * k, 4.6 * k, 'bone'); o.ball(x + 0.6 * k, y + 4 * k, 3 * k, 2 * k, 'bone', { b: -0.06 }); [[-1.8, 0.8], [2.2, 0.8]].forEach(([a, b]) => o.ball(x + a * k, y + b * k, 1.35 * k, 1.45 * k, 'hole')); o.set(x + 0.3 * k, y + 2.7 * k, hex('#2a241e')); };
{ // 뼈
  const o = cv(44, 24); for (let i = 0; i < 5; i++) { const x = 20 + i * 4; o.line(x, 17, x + 1, 8 + i * 0.6, 'bone', 0.7 - i * 0.05); o.line(x + 1, 8 + i * 0.6, x + 4, 7 + i * 0.7, 'bone', 0.85); o.line(x + 1, 17, x + 2, 9 + i * 0.6, 'bone', 0.4); } o.line(17, 18, 40, 18, 'bone', 0.7); o.line(17, 19, 40, 19, 'bone', 0.35); o.line(2, 20, 14, 21, 'bone', 0.8); o.ball(2, 20, 1.6, 1.4, 'bone'); o.ball(14, 21, 1.6, 1.4, 'bone'); skull(o, 9, 10); o.edge('#1b1613'); o.shade(22, 19, 21, 4, 0.35); o.save('bones');
}
{ // 빛나는 버섯
  const o = cv(38, 32), M = [[12, 27, 12, 14, 9, 6], [25, 28, 26, 9, 8, 5.4], [33, 29, 33, 20, 4.6, 3.4], [4, 29, 4, 22, 3.6, 2.8]]; M.forEach(([x0, y0, x1, y1, rx, ry]) => { for (let q = -1; q <= 1; q++) o.line(x0 + q, y0, x1 + q, y1, 'stem', q < 0 ? 0.75 : q ? 0.3 : 0.55); });
  M.forEach(([, , x, y, rx, ry]) => { for (let Y = Math.floor(-ry); Y <= ry * 0.35; Y++) for (let X = Math.floor(-rx); X <= rx; X++) { const u = X / rx, v = Y / ry; if (u * u + v * v > 1) continue; let t = 0.5 - u * 0.25 - v * 0.42; if (v > 0.12) t = 0.3 + (((X % 2) + 2) % 2 ? 0.12 : 0); if (H(X + 40, Y + 40, Math.round(rx)) > 0.9 && v < 0) t = 0.95; o.set(x + X, y + Y, hex(RAMP.glow[cl(Math.floor(t * 5), 0, 4)])); } }); o.edge('#0d1d24'); o.shade(18, 29, 18, 3, 0.35); o.save('gshroom');
}
{ // 보라 수정
  const o = cv(38, 44), K = [[19, 42, 6, 38, 0], [10, 42, 4.6, 24, -7], [28, 42, 4.8, 27, 7], [34, 42, 3, 13, 5], [4, 42, 2.8, 11, -3]]; K.sort((a, b) => a[3] - b[3]).reverse().forEach(([x, y, r, h, s]) => { const L = [[x - r, y], [x - r + s * 0.8, y - h * 0.74], [x + s, y - h], [x + r * 0.9 + s * 0.8, y - h * 0.7], [x + r, y]]; o.poly(L, 'vio', (X, Y) => { const c = x + s * cl((y - Y) / h, 0, 1), u = (X - c) / r; return (u < -0.25 ? 0.72 : u < 0.3 ? 0.55 : 0.28) + ((y - Y) / h > 0.78 ? 0.18 : 0) + (Math.abs(u + 0.25) < 0.16 ? 0.24 : 0); }); }); o.edge('#170c24'); o.shade(19, 41, 18, 3, 0.35); o.save('pcrys');
}
[['stalag_a', 34, 52, 1], ['stalag_b', 40, 40, 2]].forEach(([n, w, h, s]) => { // 돌기둥 (끝에 거미줄)
  const o = cv(w, h), P = s === 1 ? [[17, 11, 49], [28, 5, 22], [6, 5, 17]] : [[13, 9, 34], [28, 10, 26], [36, 3, 10]]; P.forEach(([x, r, hh], i) => { for (let Y = 0; Y < hh; Y++) { const k = Y / hh, rr = r * (0.13 + 0.87 * Math.pow(k, 0.85)) * (0.92 + H(Math.floor(Y / 4), i, s) * 0.18), cx = x + Math.sin(k * 3 + i) * 1.4; for (let X = Math.floor(cx - rr); X <= cx + rr; X++) { const u = (X - cx) / rr; let t = 0.62 - u * 0.42 + (H(Math.floor(X / 3), Math.floor(Y / 5), s + i) - 0.5) * 0.24 - k * 0.1; if (((Y + Math.round(Math.sin(X * 0.7) * 1.5)) % 9) === 0) t -= 0.22; o.set(X, h - 2 - hh + Y + 1, hex(RAMP.rock[cl(Math.floor(t * 5), 0, 4)])); } } }); o.edge('#161316');
  if (s === 1) { o.line(17, 8, 29, 30, 'silk', 0.75, 0.6, 2); o.line(18, 14, 28, 34, 'silk', 0.7, 0.45, 2); o.line(16, 12, 6, 35, 'silk', 0.75, 0.55, 2); } else { o.line(13, 12, 28, 18, 'silk', 0.8, 0.65, 3); o.line(13, 16, 27, 22, 'silk', 0.7, 0.5, 3); o.line(14, 20, 26, 27, 'silk', 0.7, 0.4, 3); } o.shade(w / 2, h - 3, w / 2, 4, 0.4); o.save(n);
});
