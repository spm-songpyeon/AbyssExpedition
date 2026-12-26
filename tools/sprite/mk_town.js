// 마을 「여명의 쉼터」 바닥 그림 + 배치표. 세 층 언덕 마을: 위 = 대장간·상점, 가운데 = 광장·빨간 집, 아래 = 훈련장·파란 집
//   node tools/sprite/mk_town.js → art/town/gen/town_ground.png (1점 = 화면 2px) · rail.png · bush_a/b.png · *_t.png (비스듬히 돌린 집) · data/town_map.json
// 자리는 모두 옛 마을 좌표(가운데 900,900). 그림 점 = (좌표 + 416) / 2, 길찾기 칸 = (좌표 + 156) / 48
const path = require('path'), fs = require('fs'), { execFileSync } = require('child_process'), png = require('./png.js');
const ROOT = path.join(__dirname, '../../'), GEN = ROOT + 'art/town/gen/', M = 130, N = 1056 + M * 2, C = 44, GO = 156, OFF = GO + M * 2;   // M = 걷는 맵 밖으로 더 그린 숲 (화면 끝이 까맣지 않게)
const cl = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), mix = (a, b, t) => a + (b - a) * t, ss = (a, b, x) => { const t = cl((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const H = (x, y, s = 0) => { let h = (Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)) >>> 0; h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const vn = (x, y, s, k) => { x /= s; y /= s; const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g); return mix(mix(H(i, j, k), H(i + 1, j, k), u), mix(H(i, j + 1, k), H(i + 1, j + 1, k), u), v); };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const P = {
  grass: ['#26371f', '#33492a', '#436034', '#56773b', '#6d9145', '#8dae56'], dirt: ['#4a3425', '#664a32', '#836142', '#a07b55', '#bb9669', '#d2b184'],
  rock: ['#28252b', '#3d3840', '#564f55', '#736a6b', '#928780', '#b3a797'], cob: ['#3f3630', '#5f5247', '#7d6d5c', '#988671', '#b3a087', '#cdbda1'],
  wood: ['#2b1c13', '#46301f', '#64452b', '#85603a', '#a67d4d', '#c79f68'], leaf: ['#17281c', '#213a24', '#2f522b', '#456f34', '#668f40', '#93b554'], leaf2: ['#1f2a18', '#33421f', '#4d5f28', '#6d8032', '#929f41', '#bcc25d'],
  pine: ['#13241f', '#1b342b', '#264a38', '#356346', '#4d8054', '#74a267'], red: ['#3a1f16', '#5f3019', '#8a4a1f', '#b56c2b', '#d8963d', '#f0c264'] };
for (const k in P) P[k] = P[k].map(hex);
const tone = (r, i) => P[r][cl(Math.floor(i), 0, 5)];
function cv(w, h) { const px = new Uint8Array(w * h * 4); return { w, h, px, set(x, y, c, a = 1) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= w || y >= h) return; const i = (y * w + x) * 4, A = px[i + 3] / 255, n = a + A * (1 - a); for (let k = 0; k < 3; k++) px[i + k] = Math.round((c[k] * a + px[i + k] * A * (1 - a)) / (n || 1)); px[i + 3] = Math.round(n * 255); }, mul(x, y, f) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= w || y >= h) return; const i = (y * w + x) * 4; for (let k = 0; k < 3; k++) px[i + k] = Math.min(255, px[i + k] * (Array.isArray(f) ? f[k] : f)); }, save(p) { png.write(p, { w, h, px: Buffer.from(px) }); } }; }
const G = cv(N, N), A = v => (v + OFF) / 2;      // 좌표 → 그림 점

// ---------------------------------------------------------------- 층 모양
const EA = i => (i < 13 ? 18 : i < 34 ? 17 : 16), EB = i => (i < 10 ? 26 : i < 34 ? 27 : 26);   // 절벽 윗줄이 시작하는 칸
const FACE = 2, FP = FACE * 24;                                                                // 절벽 높이 2칸 = 48점
const STAIRS = [{ e: 'A', i: 20, n: 4, k: 'stone' }, { e: 'A', i: 31, n: 2, k: 'wood' }, { e: 'B', i: 20, n: 4, k: 'stone' }, { e: 'B', i: 16, n: 2, k: 'wood' }];
const inSt = (e, i) => STAIRS.some(s => s.e === e && i >= s.i && i < s.i + s.n);
const line = (f, s) => { const o = new Float32Array(N); for (let x = 0; x < N; x++) { const c = (x - M) / 24 - 0.5, i = Math.floor(c), t = ss(0.18, 0.82, c - i); o[x] = M + mix(f(i), f(i + 1), t) * 24 + (inSt(s, Math.floor((x - M) / 24)) ? 0 : (vn(x, 0, 17, s.charCodeAt(0)) - 0.5) * 7 + (vn(x, 9, 5, 3) - 0.5) * 3); } return o; };
const LA = line(EA, 'A'), LB = line(EB, 'B');
const inside = (x, y) => { const X = x * 2 - OFF - 900, Y = y * 2 - OFF - 905, a = Math.atan2(Y, X), w = 1 + (vn(Math.cos(a) * 5 + 9, Math.sin(a) * 5 + 9, 1, 5) - 0.5) * 0.1; return Math.pow(Math.abs(X) / (640 * w), 2.7) + Math.pow(Math.abs(Y) / (690 * w), 2.7) <= 1; };

// ---------------------------------------------------------------- 길 · 광장
const seg = (x, y, a, b) => { const [x0, y0] = a, [x1, y1] = b, dx = x1 - x0, dy = y1 - y0, t = cl(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)); return Math.hypot(x - x0 - dx * t, y - y0 - dy * t); };
const PATHS = [[50, [[900, 270], [905, 480], [900, 670]]], [32, [[900, 600], [740, 610], [560, 590]]], [34, [[900, 610], [1100, 628], [1250, 625], [1380, 650]]], [50, [[900, 740], [900, 1150]]], [32, [[1380, 770], [1330, 850], [1180, 900], [1000, 915]]], [32, [[800, 960], [620, 1075], [440, 1080]]], [30, [[640, 1070], [660, 1150]]], [30, [[660, 1225], [640, 1310], [560, 1390]]], [50, [[900, 1220], [905, 1400], [895, 1560]]], [40, [[895, 1560], [930, 1680], [880, 1980]]], [32, [[900, 1470], [1060, 1480], [1190, 1460]]], [24, [[1080, 960], [1210, 1055], [1360, 1020]]]];
const pathD = (x, y) => { let m = 1e9; const X = x * 2 - OFF, Y = y * 2 - OFF; for (const [w, p] of PATHS) for (let i = 0; i + 1 < p.length; i++) m = Math.min(m, (seg(X, Y, p[i], p[i + 1]) - w) / 2); m += (vn(x, y, 13, 21) - 0.5) * 9 + (vn(x, y, 4, 22) - 0.5) * 4; const q = Math.hypot((X - 545) / 200, (Y - 1400) / 128); m = Math.min(m, (q - 1) * 70 + (vn(x, y, 10, 23) - 0.5) * 9); return m; };
const PX = A(900), PY = A(918);
const plaza = (x, y) => Math.hypot(x - PX, (y - PY) / 0.78);

function grass(x, y, dark) {
  let t = vn(x, y, 46, 1) * 0.6 + vn(x, y, 19, 2) * 0.4 + (H(x >> 1, y >> 1, 3) - 0.5) * 0.035;
  let k = t < 0.36 ? 2 : t < 0.66 ? 3 : 3.99; if (t > 0.74) k = 4;
  return k - (dark || 0);
}
const PD = new Float32Array(N * N); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) PD[y * N + x] = pathD(x, y);
const lev = (x, y) => y < LA[x] ? 2 : y < LA[x] + FP ? -2 : y < LB[x] ? 1 : y < LB[x] + FP ? -1 : 0;     // 음수 = 절벽 앞면
// 1) 풀 · 흙 · 광장
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  const d = PD[y * N + x], r = plaza(x, y); let c;
  if (r < 87) {   // 돌 광장: 둥글게 돌려 깐 돌
    const ring = Math.floor(r / 9.2), an = (Math.atan2((y - PY) / 0.78, x - PX) / 6.28318 + 1) % 1, n = Math.max(6, Math.round(6.28 * (ring + 0.5) * 9.2 / 12)), q = an * n + (ring % 2) * 0.5 + H(ring, 1, 5), id = Math.floor(q) % n, u = (q - Math.floor(q)), v = r / 9.2 - ring, W = 6.28 * r / n;
    const h = H(id, ring, 7); let k = 2.6 + h * 1.5;
    const du = Math.min(u, 1 - u) * W, dv = Math.min(v, 1 - v) * 9.2 * 0.85;
    if (du < 0.75 || dv < 0.75) k = 0.6; else { const ux = Math.cos(an * 6.283), uy = Math.sin(an * 6.283), l = (-(v - 0.5) * (ux * 0.5 + uy * 0.8) + (u - 0.5) * (-uy * 0.5 + ux * 0.8) * -1); if (l > 0.25) k += 0.9; else if (l < -0.28) k -= 0.9; if (H(x, y, 8) > 0.965) k -= 1; }
    if (ring === 9) k += 0.3; if (vn(x, y, 14, 9) > 0.78 && k < 2) { c = tone('grass', 2 + H(x, y, 1)); } else c = tone('cob', k);
    if (r > 85.4) c = tone('cob', 0);
  } else if (d < 0) {
    const t = vn(x, y, 22, 11) * 0.6 + vn(x, y, 8, 12) * 0.4; let k = t < 0.34 ? 2 : t < 0.68 ? 3 : 4; if (d > -2.2) k = 1.5; else if (d > -4.5) k = Math.min(k, 2);
    if (H(x, y, 13) > 0.985) k -= 1; c = tone('dirt', k);
  } else { let k = grass(x, y); if (d < 2) k -= 0.9; c = tone('grass', k); }
  G.set(x, y, c);
}
// 2) 풀잎 · 꽃 · 자갈
const tuft = (x, y, k, big) => { const t = Math.min(5, k + 1), D = tone('grass', k - 1.2), L = tone('grass', t); (big ? [[0, 0, 3], [2, 0, 5], [4, 0, 4], [6, 0, 3]] : [[0, 0, 2], [2, 0, 3], [4, 0, 2]]).forEach(([a, , h], i) => { for (let q = 0; q < h; q++) G.set(x + a + (q > 1 ? (i === 0 ? -1 : i === (big ? 3 : 2) ? 1 : 0) : 0), y - q, q === h - 1 ? L : tone('grass', t - 0.8)); G.set(x + a + 1, y, D); }); };
const FL = [['#e9e2cf', '#d9b24a'], ['#e8c64f', '#a8762a'], ['#c9617a', '#f0d27a'], ['#8d7bd0', '#e9dca0'], ['#dd7f45', '#ffe08a']].map(p => p.map(hex));
for (let j = 0; j < N; j += 8) for (let i = 0; i < N; i += 8) {
  const x = i + Math.floor(H(i, j, 31) * 7), y = j + Math.floor(H(i, j, 32) * 7); if (x >= N - 8 || y >= N - 8 || y < 8) continue; const d = PD[y * N + x], r = H(i, j, 33), pl = plaza(x, y);
  if (pl < 96) continue;
  if (d > 5) { const k = grass(x, y), f = vn(x, y, 34, 40);
    if (f > 0.72 && r < 0.42) { const q = FL[Math.floor(vn(x, y, 90, 41) * 6.99) % 5]; for (const [a, b] of [[0, -1], [-1, 0], [1, 0], [0, 1]]) G.set(x + a, y + b, b === 1 ? q[0].map(v => v * 0.75) : q[0]); G.set(x, y, q[1]); G.set(x, y + 2, tone('grass', 1.5)); G.set(x + 1, y + 2, tone('grass', 1.5)); }
    else if (r < 0.34) tuft(x, y, k, r < 0.09);
    else if (r > 0.985) { for (let b = 0; b < 4; b++) for (let a = 0; a < 6; a++) if (!((a === 0 || a === 5) && (b === 0 || b === 3))) G.set(x + a, y + b, tone('rock', b === 0 ? 5 : a < 2 ? 4 : b === 3 ? 1 : 3)); G.set(x + 6, y + 3, tone('grass', 1)); } }
  else if (d < -5 && r < 0.13) { const s = r < 0.05 ? 3 : 2; for (let b = 0; b < s - 1; b++) for (let a = 0; a < s; a++) G.set(x + a, y + b, tone('dirt', b === 0 ? 5 : 3)); for (let a = 0; a < s; a++) G.set(x + a, y + s - 1, tone('dirt', 1)); }
  else if (d > -1 && d <= 5 && r < 0.6) tuft(x, y, 3, r < 0.15);
}
// 3) 절벽 앞면
function cliff(L, seed, name) {
  const cx = 15, cy = 12, pt = (i, j) => [(i + 0.5 + (H(i, j, seed) - 0.5) * 0.8 + (j & 1) * 0.5) * cx, (j + 0.5 + (H(i, j, seed + 1) - 0.5) * 0.7) * cy];
  for (let x = 0; x < N; x++) for (let v = 0; v < FP; v++) {
    const y = Math.floor(L[x]) + v; const X = x + (vn(x, v, 7, seed + 5) - 0.5) * 5, V = v + (vn(x, v, 6, seed + 6) - 0.5) * 4 + (L[x] - Math.floor(L[x]));
    let b1 = 1e9, b2 = 1e9, id = [0, 0], q = null; const gi = Math.floor(X / cx), gj = Math.floor(V / cy);
    for (let j = gj - 1; j <= gj + 1; j++) for (let i = gi - 2; i <= gi + 1; i++) { const p = pt(i, j), dd = Math.hypot((X - p[0]) * 0.8, V - p[1]); if (dd < b1) { b2 = b1; b1 = dd; id = [i, j]; q = p; } else if (dd < b2) b2 = dd; }
    let k = 2.5 + (H(id[0], id[1], seed + 2) - 0.5) * 1.1 - (X - q[0]) / cx * 1.3 - (V - q[1]) / cy * 1.9;
    if (b2 - b1 < 1.5) k = 0.3; else if (b2 - b1 < 2.8 && (V > q[1] || X > q[0])) k -= 0.9;
    k -= ss(0.55, 1, v / FP) * 1.1; if (H(x, v, seed + 3) > 0.97) k += 0.8;
    let c = tone('rock', k);
    const moss = vn(x, v, 11, seed + 8); if (moss > 0.7 && b2 - b1 > 1.5 && k > 1.6) c = tone('grass', k - 0.6);
    G.set(x, y, c);
  }
  for (let x = 0; x < N; x++) {   // 윗입술: 늘어진 풀, 덩굴, 밑그늘
    const e = Math.floor(L[x]), h = 4 + Math.floor(vn(x, 1, 4, seed + 9) * 6 + H(x >> 1, 2, seed) * 3);
    const st = inSt(name, Math.floor((x - M) / 24)); if (st) continue;
    for (let v = -2; v < h; v++) G.set(x, e + v, tone('grass', v < 0 ? 4.6 : v < h * 0.45 ? 3.6 : v < h - 1 ? 2.6 : 1.4)); G.mul(x, e + h, 0.55); G.mul(x, e + h + 1, 0.72);
    if (vn(x, 5, 9, seed + 12) > 0.74) { const l = 14 + vn(x, 7, 5, seed + 13) * 24; for (let v = h; v < l; v++) if (H(x, v >> 1, seed + 14) > 0.25) G.set(x + Math.round(Math.sin(v * 0.4)), e + v, tone('leaf', 2 + H(x, v, seed + 15) * 2.6 - v / l)); }
    for (let v = 0; v < 15; v++) G.mul(x, e + FP + v, v < 3 ? 0.55 : v < 8 ? 0.7 : 0.86);
    if (H(x, 3, seed) > 0.86) tuft(x, e + FP + 2 + Math.floor(H(x, 4, seed) * 5), 2.4, H(x, 5, seed) > 0.5);
    if (H(x, 6, seed) > 0.955) { const w = 5 + Math.floor(H(x, 7, seed) * 6), hh = 4 + Math.floor(H(x, 8, seed) * 3); for (let b = 0; b < hh; b++) for (let a = 0; a < w; a++) { if ((b === 0 || b === hh - 1) && (a === 0 || a === w - 1)) continue; G.set(x + a, e + FP - 1 + b, tone('rock', b === 0 ? 5 : a < w * 0.4 ? 4 : b === hh - 1 ? 1 : 2.6)); } }
  }
}
cliff(LA, 100, 'A'); cliff(LB, 200, 'B');
// 4) 계단
for (const s of STAIRS) {
  const x0 = s.i * 24 + M, w = s.n * 24, L = s.e === 'A' ? LA : LB, y0 = (s.e === 'A' ? EA(s.i) : EB(s.i)) * 24 - 4 + M, len = FP + 4 + 12, R = s.k === 'stone' ? 'cob' : 'wood', ch = s.k === 'stone' ? 6 : 3, st = s.k === 'stone' ? 8 : 6;
  for (let y = 0; y < len; y++) for (let x = 0; x < w; x++) {
    const m = y % st, n = Math.floor(y / st); let k;
    if (x < ch || x >= w - ch) { const a = x < ch ? x : x - (w - ch), jo = Math.floor(y / 11); k = s.k === 'stone' ? (a === 0 || a === ch - 1 ? 1 : y % 11 === 0 ? 1 : 3.6 + H(jo, x < ch ? 1 : 2, 61) + (a === 1 ? 1 : 0)) : (a === 0 ? 1 : a === 1 ? 4 : 2); }
    else { const u = s.k === 'stone' ? (x + n * 13) % 26 : 9; k = m < st - 3 ? 3.5 + H(n, Math.floor((x + n * 13) / 26), 62) * 1.1 + (m === 0 ? 1 : 0) : m === st - 3 ? 1.6 : 1; if (u === 0 && m < st - 2) k -= 1.6; if (H(x, y, 63) > 0.96) k -= 1; if (s.k === 'stone' && (H(n, 5, 64) * w * 1.6 | 0) - x > -4 && (H(n, 5, 64) * w * 1.6 | 0) - x < 2 && m < 3) k -= 0.8; if (x < ch + 3) k -= 0.8; }
    if (s.k === 'stone' && x > ch && x < w - ch && vn(x + x0, y, 7, 65) > 0.83) { G.set(x0 + x, y0 + y, tone('grass', 2 + H(x, y, 66) * 1.6)); continue; }
    G.set(x0 + x, y0 + y, tone(R, k));
  }
  for (let x = 1; x < w; x++) for (let v = 0; v < 5; v++) G.mul(x0 + x, y0 + len + v, v < 2 ? 0.62 : 0.82);
  const post = (px, py, big) => { for (let y = 0; y < big; y++) for (let x = 0; x < 9; x++) { const cap = y < 3, k = cap ? (y === 0 ? 5 : 4) : x < 2 ? 4 : x > 6 ? 1.5 : 3; if (!cap && (x === 0 || x === 8)) continue; G.set(px + x, py - big + y, tone(R, y === 3 ? 1 : k)); } for (let x = -1; x < 11; x++) for (let v = 0; v < 2; v++) G.mul(px + x, py + v, 0.65); };
  if (s.k === 'stone') { post(x0 - 2, y0 + 2, 14); post(x0 + w - 7, y0 + 2, 14); post(x0 - 2, y0 + len + 1, 15); post(x0 + w - 7, y0 + len + 1, 15); }
}
// 5) 나무
function blob(o, cx, cy, rx, ry, R, seed, b0) { for (let y = Math.floor(cy - ry - 2); y <= cy + ry + 2; y++) for (let x = Math.floor(cx - rx - 2); x <= cx + rx + 2; x++) { const u = (x - cx) / rx, v = (y - cy) / ry, an = Math.atan2(v, u), e = 1 + (H(Math.floor(an * 4.2 + seed), 3, seed) - 0.5) * 0.28, d = Math.hypot(u, v) / e; if (d > 1) continue; let k = 2.7 + b0 - u * 0.9 - v * 1.7 + (H(x >> 1, y >> 1, seed) - 0.5) * 1.5; if (d > 0.84 && v > 0.1) k -= 1.1; o.set(x, y, tone(R, k)); } }
const RAMP = ['leaf', 'leaf', 'leaf2', 'leaf', 'pine'];
function tree(o, cx, fy, seed, dim = 0) {
  const r = H(seed, 1, 71), kind = r < 0.3 ? 'pine' : 'round', R = kind === 'pine' ? 'pine' : r > 0.955 ? 'red' : RAMP[Math.floor(H(seed, 2, 71) * 4)], sc = 0.86 + H(seed, 3, 71) * 0.34;
  for (let y = -5; y <= 5; y++) for (let x = -20; x <= 22; x++) if ((x - 2) ** 2 / 400 + y * y / 25 < 1) o.mul(cx + x, fy + y, 0.62);
  if (kind === 'pine') { const h = 62 * sc; for (let y = 0; y < 9; y++) for (let x = -2; x <= 2; x++) o.set(cx + x, fy - y, tone('wood', x < -1 ? 3 : x > 1 ? 0.5 : 2)); for (let q = 0; q < 5; q++) { const top = fy - h + q * h * 0.155, bh = h * 0.27, bw = (6 + q * 4.6) * sc; for (let y = 0; y < bh; y++) { const t = y / bh, w = 1 + bw * t; for (let x = Math.floor(-w); x <= w; x++) { const rag = (H(Math.floor((x + 90) / 3), q, seed) - 0.5) * 5 * t; if (y > bh - 1.5 + rag) continue; let k = 3 - x / (w + 1) * 1.1 - t * 1.1 + (1 - t) * 0.5 + (H((x + 50) >> 1, (y + q * 9) >> 1, seed) - 0.5) * 1.2 - dim; if (y > bh - 4 + rag) k -= 1; o.set(cx + x, top + y, tone(R, k)); } } } return; }
  for (let y = 0; y < 20 * sc; y++) for (let x = -3; x <= 3; x++) { const w = 3 + (y < 3 ? 1 : 0); if (Math.abs(x) > w) continue; o.set(cx + x, fy - y, tone('wood', x < -1 ? 3.4 : x > 1 ? 0.6 : 2 + (H(x, y >> 1, seed) - 0.5))); }
  const cy = fy - 36 * sc, L = []; for (let i = 0; i < 15; i++) { const a = H(i, 4, seed) * 6.283, d = Math.sqrt(H(i, 5, seed)); L.push([cx + Math.cos(a) * d * 17 * sc, cy + Math.sin(a) * d * 14 * sc, (8.5 + H(i, 6, seed) * 4) * sc]); } L.push([cx - 12 * sc, cy + 9 * sc, 9 * sc], [cx + 13 * sc, cy + 8 * sc, 9 * sc], [cx, cy + 11 * sc, 10 * sc]);
  L.forEach(b => blob(o, b[0] + 1, b[1] + 2, b[2] + 1.6, b[2] * 0.86 + 1.6, R, seed, -9)); L.sort((a, b) => a[1] - b[1]).forEach((b, i) => blob(o, b[0], b[1], b[2], b[2] * 0.86, R, seed + i, -(b[1] - cy) / 22 * 0.7 - (b[0] - cx) / 26 * 0.5 + 0.15 - dim));
}
function bush(o, cx, fy, seed, fl) { for (let x = -13; x <= 15; x++) for (let y = -2; y <= 3; y++) if (x * x / 200 + y * y / 9 < 1) o.mul(cx + x, fy + y, 0.62); const L = [[-8, -6, 7], [7, -6, 7.5], [0, -10, 8], [0, -5, 8]]; L.forEach(b => blob(o, cx + b[0], fy + b[1] + 1, b[2] + 1.5, b[2] * 0.85 + 1.2, 'leaf', seed, -9)); L.forEach((b, i) => blob(o, cx + b[0], fy + b[1], b[2], b[2] * 0.85, H(seed, 9, 1) < 0.5 ? 'leaf' : 'leaf2', seed + i, 0.3)); if (fl) for (let i = 0; i < 7; i++) { const x = cx - 11 + H(i, 1, seed) * 22, y = fy - 14 + H(i, 2, seed) * 11, q = FL[seed % 5]; o.set(x, y, q[0]); o.set(x + 1, y, q[0]); o.set(x, y + 1, q[0].map(v => v * 0.8)); o.set(x + 1, y + 1, q[1]); } }

// ---------------------------------------------------------------- 집 (비스듬히) · 소품 자리
const HOUSES = [['smithy_t', '../smithy_town', 560, 529, -0.14, 196, 125], ['shop_t', 'shop', 1238, 562, 0.16, 215, 125], ['house_red_t', 'house_red', 430, 1046, -0.18, 165, 125], ['house_blue_t', 'house_blue', 1250, 1432, 0.18, 200, 130]];
const IM = {}, SPR = [], block = []; // 막힌 칸 네모
for (const [out, src, x, y, s, hw, dep] of HOUSES) { const im = png.read(GEN + src + '.png'), add = Math.ceil(Math.abs(s) * im.w); execFileSync('node', [path.join(__dirname, 'tilt.js'), GEN + src + '.png', GEN + out + '.png', String(s)]); SPR.push([out, x, y, Math.round(add / 2)]); IM[out] = png.read(GEN + out + '.png'); block.push({ x, y, s, hw, dep });
  const X = A(x), Y = A(y); for (let dx = -im.w / 4 + 4; dx < im.w / 4 + 16; dx++) for (let dy = -46; dy < 46; dy++) { const o = Math.max(0, dx - im.w / 4 + 2), k = dy - dx * s; if (k < 6 - o * 0.5 && k > -34 + o * 2.2) G.mul(X + dx, Y + dy, k > 2 ? 0.8 : 0.62); } }
const PROPS = [['barrels', 1512, 590, 52, 40], ['well', 1205, 1060, 55, 50], ['cart', 1440, 905, 70, 50], ['crates', 1355, 1090, 62, 46], ['logs', 1035, 1545, 58, 40], ['board', 690, 872, 56, 26], ['planter', 1105, 860, 66, 44], ['planter', 1062, 1062, 66, 44], ['planter', 742, 1052, 66, 44], ['planter', 1048, 612, 0, 0], ['crates', 1430, 1520, 62, 46], ['logs', 350, 1230, 0, 0]].filter(p => p[3]);
for (const [n, x, y, hw, dep] of PROPS) { SPR.push([n, x, y, 0]); block.push({ x, y, s: 0, hw, dep }); }
const LAMPS = [[832, 420], [1022, 650], [778, 650], [1090, 772], [786, 1132], [1012, 1132], [768, 1356], [968, 1500]];
LAMPS.forEach(([x, y]) => block.push({ x, y, s: 0, hw: 10, dep: 14 }));
block.push({ x: 900, y: 940, s: 0, hw: 42, dep: 34 });
const BUSH = [[1010, 548, 0], [1068, 570, 1], [345, 585, 1], [330, 545, 0], [612, 1038, 1], [585, 1000, 0], [1010, 1412, 1], [1052, 1440, 0], [1300, 800, 0], [1490, 1010, 1], [330, 1290, 0], [760, 1262, 1], [1010, 1262, 0], [540, 830, 0], [620, 836, 1], [1130, 790, 1], [1470, 700, 0], [1200, 690, 0]];
// 걸을 수 있는 칸
const grid = []; for (let j = 0; j < C; j++) { let r = ''; for (let i = 0; i < C; i++) {
  const x = i * 48 + 24 - GO, y = j * 48 + 24 - GO, ax = i * 24 + 12 + M, ay = j * 24 + 12 + M; let ok = inside(ax, ay) || (Math.abs(x - 900) < 60 && y > 240 && y < 900);
  for (const [f, e] of [[EA, 'A'], [EB, 'B']]) { const c = f(i); if (j >= c && j < c + FACE) ok = ok && inSt(e, i); }
  for (const b of block) { const ov = (px, py) => Math.abs(px - b.x) < b.hw + 4 && py > b.y - b.dep && py < b.y + Math.max(0, (px - b.x) * b.s) + 6; let n = 0; for (let v = -18; v <= 18; v += 6) for (let u = -18; u <= 18; u += 6) if (ov(x + u, y + v)) n++; if (n >= (b.hw < 20 ? 6 : 22)) ok = false; }
  for (const [n, X, Y, bb] of SPR.slice(0, 4)) { const im = IM[n]; let q = 0; for (let v = -20; v <= 20; v += 8) for (let u = -20; u <= 20; u += 8) { const px = Math.round(x + u - X + im.w / 2), py = Math.round(y + v - (Y + bb) + im.h); if (px >= 0 && py >= 0 && px < im.w && py < im.h && im.px[(py * im.w + px) * 4 + 3] > 100) q++; } if (q > 11) ok = false; }   // 집 그림 뒤는 안 보이니 못 가요
  if (Math.abs(x - 1250) < 235 && y > 1092 && y < 1310) ok = false;               // 파란 집 지붕이 솟은 자리와 집 뒤 틈
  r += ok ? '1' : '0'; } grid.push(r); }
// 시작 자리에서 걸어갈 수 없는 칸은 지워요
{ const g = grid.map(r => [...r]), S = [[22, 25]], seen = {}; while (S.length) { const [i, j] = S.pop(), k = i + ',' + j; if (seen[k] || !g[j] || g[j][i] !== '1') continue; seen[k] = 1; S.push([i + 1, j], [i - 1, j], [i, j + 1], [i, j - 1]); } for (let j = 0; j < C; j++) grid[j] = g[j].map((c, i) => seen[i + ',' + j] ? '1' : '0').join(''); }
const walkAt = (x, y) => { const i = Math.floor((x + GO) / 48), j = Math.floor((y + GO) / 48); return i >= 0 && j >= 0 && i < C && j < C && grid[j][i] === '1'; };
// 숲: 바닥을 어둡게 깔고, 걷는 자리를 가리지 않는 나무만 뒤에서부터
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (!inside(x, y) && !(Math.abs(x * 2 - OFF - 900) < 70 && y > A(230) && y < A(900)) && lev(x, y) >= 0) { const X = x * 2 - OFF, Y = y * 2 - OFF, d = Math.max(Math.abs(X - 900) / 640, Math.abs(Y - 905) / 690); G.mul(x, y, d > 1.02 + vn(x, y, 20, 80) * 0.05 ? [0.55, 0.62, 0.6] : [0.78, 0.82, 0.8]); }
const T = []; for (let j = 0; j < 55; j++) for (let i = 0; i < 54; i++) { const ax = i * 25 + H(i, j, 81) * 18 - 10, ay = j * 25 + H(i, j, 82) * 16 + 8; T.push([ax, ay, i * 100 + j]); }
T.sort((a, b) => a[1] - b[1]); let nt = 0;
for (const [ax, ay, s] of T) { const xi = cl(Math.round(ax), 0, N - 1); if (ay < N && (inside(ax, ay) || lev(xi, cl(Math.round(ay), 0, N - 1)) < 0)) continue; const X = ax * 2 - OFF, Y = ay * 2 - OFF; if (Math.abs(X - 900) < 95 && (Y > 170 && Y < 900 || Y > 1500 && Y < 1800)) continue;
  let hit = false; for (let u = -44; u <= 44 && !hit; u += 22) for (let v = -132; v <= 0; v += 22) if (walkAt(X + u, Y + v)) { hit = true; break; }
  for (const [n, x, y] of SPR.slice(0, 4)) { const im = IM[n]; if (Math.abs(X - x) < im.w / 2 + 6 && Y > y - 60 && Y - 120 < y) hit = true; }
  if (hit) { if (H(s, 1, 83) < 0.6 && !walkAt(X, Y - 30) && !walkAt(X - 24, Y) && !walkAt(X + 24, Y)) bush(G, Math.round(ax), Math.round(ay), s, H(s, 2, 83) < 0.35); continue; }
  if (Math.abs(X - 1512) < 90 && Y > 520 && Y < 700) continue;   // 상점 오른쪽 통 자리
  tree(G, Math.round(ax), Math.round(ay), s + 7, ss(0.98, 1.35, Math.max(Math.abs(X - 900) / 640, Math.abs(Y - 905) / 690)) * 1.3); nt++; }
BUSH.forEach(([x, y, f], i) => bush(G, Math.round(A(x)), Math.round(A(y)), i * 7 + 3, f));
// 북문 · 남쪽 길목: 돌기둥
for (const [x, y] of [[822, 330], [978, 330], [822, 1590], [978, 1590]]) { const X = A(x), Y = A(y); for (let v = 0; v < 26; v++) for (let u = -6; u <= 6; u++) { const cap = v < 5; if (!cap && Math.abs(u) > 5) continue; G.set(X + u, Y - 26 + v, tone('cob', cap ? (v === 0 ? 5 : v === 4 ? 1 : 4) : (v - 5) % 7 === 0 ? 1 : u < -3 ? 4 : u > 3 ? 1.5 : 2.6 + H(u >> 2, v / 7 | 0, 4))); } for (let u = -7; u < 12; u++) for (let v = 0; v < 4; v++) G.mul(X + u, Y + v, 0.65); }
// 훈련장 울타리 (뒤쪽만)
const fence = (x0, x1, y) => { for (let x = A(x0); x < A(x1); x++) { for (const o of [5, 10]) for (let q = 0; q < 2; q++) G.set(x, A(y) - o + q, tone('wood', q ? 2 : 4.4)); G.mul(x, A(y) + 1, 0.75); } for (let x = A(x0); x <= A(x1); x += 18) { for (let v = 0; v < 15; v++) for (let u = 0; u < 3; u++) G.set(x + u, A(y) - 14 + v, tone('wood', v === 0 ? 5 : u === 0 ? 4 : u === 2 ? 1 : 2.8)); } }; fence(385, 560, 1290);
G.save(GEN + 'town_ground.png');

// ---------------------------------------------------------------- 난간 (절벽 끝, 캐릭터 앞에 그려요)
{ const o = cv(24, 20); for (const y of [6, 11]) for (let x = 0; x < 24; x++) { o.set(x, y, tone('wood', 4.6)); o.set(x, y + 1, tone('wood', 3 - (H(x >> 2, y, 5) < 0.3 ? 1 : 0))); o.set(x, y + 2, tone('wood', 0.6)); } for (let y = 1; y < 19; y++) for (let x = 10; x < 14; x++) o.set(x, y, tone('wood', y === 1 ? 5 : x === 10 ? 4 : x === 13 ? 0.7 : 2.7)); o.save(GEN + 'rail.png'); }
const rails = []; for (const [f, L, e] of [[EA, LA, 'A'], [EB, LB, 'B']]) for (let i = 0; i < C; i++) { const j = f(i), up = grid[j - 1][i] === '1'; if (inSt(e, i) || f(i - 1) !== j || f(i + 1) !== j || !(up || (e === 'B' && i > 23 && i < 34))) continue; rails.push([i * 48 + 24 - GO, Math.round(L[i * 24 + 12 + M] * 2 - OFF) + 3]); }
const town = { n: C, m: M * 2, grid, sprites: SPR, lamps: LAMPS, rails, npc: [545, 606], fire: [900, 918], portal: [900, 300], start: [900, 1080], dummies: [[470, 1375], [610, 1365], [545, 1450]], sign: [545, 1500], st: STAIRS.map(s => [s.i, s.e === 'A' ? EA(s.i) : EB(s.i), s.n]) };
if (process.argv[2]) {   // 미리 보기: 소품까지 겹친 그림 (화면 2px → 1px 로 줄여서)
  const o = cv(N, N); o.px.set(G.px); const all = SPR.map(([n, x, y, b]) => [n, x, y, b, 1]).concat(LAMPS.map(([x, y]) => ['lamp', x, y, 0, 1]), rails.map(([x, y]) => ['rail', x, y, 0, 2])).sort((a, b) => a[2] - b[2]);
  for (const [n, x, y, b, sc] of all) { const im = IM[n] || (IM[n] = png.read(GEN + n + '.png')), w = im.w * sc / 2, h = im.h * sc / 2, X0 = Math.round(A(x) - w / 2), Y0 = Math.round(A(y) + b / 2 - h); for (let v = 0; v < h; v++) for (let u = 0; u < w; u++) { const i = (Math.floor(v * 2 / sc) * im.w + Math.floor(u * 2 / sc)) * 4; if (im.px[i + 3] > 100) o.set(X0 + u, Y0 + v, [im.px[i], im.px[i + 1], im.px[i + 2]]); } }
  if (process.argv[3]) for (let j = 0; j < C; j++) for (let i = 0; i < C; i++) if (grid[j][i] === '0') for (let q = 0; q < 576; q++) o.set(i * 24 + q % 24 + M, j * 24 + (q / 24 | 0) + M, [255, 40, 40], 0.4);
  const X = 130 + M, Y = 90 + M, W = 800, HH = 860, p = Buffer.alloc(W * HH * 4); for (let y = 0; y < HH; y++) o.px.subarray(((y + Y) * N + X) * 4, ((y + Y) * N + X + W) * 4).forEach((v, k) => p[y * W * 4 + k] = v); png.write(process.argv[2], { w: W, h: HH, px: p }); }
fs.writeFileSync(ROOT + 'data/town_map.json', JSON.stringify(town)); console.log('나무', nt, '난간', rails.length, '걷는 칸', grid.join('').split('1').length - 1); console.log(grid.join('\n').replace(/0/g, '·').replace(/1/g, '#'));
