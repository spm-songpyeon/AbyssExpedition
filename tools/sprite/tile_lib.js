// 3·4·5막 바닥 타일을 그리는 붓 모음 (mk_tiles3.js 가 써요). 한 점 = 화면 2px
const png = require('./png.js'), path = require('path');
const U = v => v >>> 0;
const H = (x, y, s = 0) => { let h = U(Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)); h = U(Math.imul(h ^ (h >>> 13), 1274126177)); return U(h ^ (h >>> 16)) / 4294967296; };
const mod = (a, n) => ((a % n) + n) % n, clamp = (v, a, b) => Math.max(a, Math.min(b, v)), mix = (a, b, t) => a + (b - a) * t;
const sm = t => t * t * (3 - 2 * t), step = (a, b, x) => sm(clamp((x - a) / (b - a), 0, 1));
const N = (x, y, W, Hh, nx, ny, s) => { nx = Math.max(1, Math.round(nx)); ny = Math.max(1, Math.round(ny)); const fx = x / W * nx, fy = y / Hh * ny, i = Math.floor(fx), j = Math.floor(fy), u = sm(fx - i), v = sm(fy - j), g = (a, b) => H(mod(a, nx), mod(b, ny), s); return mix(mix(g(i, j), g(i + 1, j), u), mix(g(i, j + 1), g(i + 1, j + 1), u), v); };
function cells(x, y, W, Hh, nx, ny, s, o = {}) {
  nx = Math.round(nx); ny = Math.round(ny);   // 칸 수가 딱 떨어져야 타일 끝이 이어져요
  const cw = W / nx, chh = Hh / ny, i = Math.floor(x / cw), j = Math.floor(y / chh), jit = o.jit ?? 0.72, wt = o.wt ?? 5, bx = o.box ?? 0.35, sy = o.sy ?? 1; let a = [1e9], b = [1e9];
  for (let q = -2; q <= 2; q++) for (let p = -2; p <= 2; p++) {
    const ci = i + p, cj = j + q, mi = mod(ci, nx), mj = mod(cj, ny), sh = o.stag ? mod(cj, 2) * 0.5 : 0;
    const px = (ci + sh + 0.5 + (H(mi, mj, s) - 0.5) * jit) * cw, py = (cj + 0.5 + (H(mi, mj, s + 1) - 0.5) * jit) * chh, dx = x - px, dy = (y - py) * sy;
    const d = Math.max(Math.abs(dx), Math.abs(dy)) * bx + Math.hypot(dx, dy) * (1 - bx) - H(mi, mj, s + 2) * wt, r = [d, px, py, H(mi, mj, s + 3), mi, mj];
    if (d < a[0]) { b = a; a = r; } else if (d < b[0]) b = r;
  }
  const nx2 = b[1] - a[1], ny2 = (b[2] - a[2]) * sy, L = Math.hypot(nx2, ny2) || 1;
  return { e: b[0] - a[0], id: a[3], l: (-nx2 * 0.45 - ny2 * 0.9) / L, u: (x - a[1]) / cw, v: (y - a[2]) / chh, a: a[4], b: a[5], id2: b[3] };
}
const Q = f => Math.round(f / 0.055) * 0.055;
const mul = (c, f) => [c[0] * f, c[1] * f, c[2] * f], lerp = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const scatter = (n, W, Hh, s, r0, r1) => { const o = []; for (let i = 0; i < n; i++) { const gx = H(i, 1, s) * W, gy = H(i, 2, s) * Hh; const k = 1 + Math.floor(H(i, 3, s) * 4); for (let j = 0; j < k; j++) o.push({ x: gx + (H(i, j, s + 4) - 0.5) * 22 * (j ? 1 : 0), y: gy + (H(i, j, s + 5) - 0.5) * 14 * (j ? 1 : 0), r: mix(r0, r1, H(i, j, s + 6) ** 2), t: 0.9 + H(i, j, s + 7) * 0.2 }); } return o; };
function pebbles(list, W, Hh, x, y, col, base) {
  let c = base; for (const p of list) { const dx = mod(x - p.x + W / 2, W) - W / 2, dy = mod(y - p.y + Hh / 2, Hh) - Hh / 2; if (Math.abs(dx) > p.r * 1.3 || Math.abs(dy) > p.r * 1.3 + 2) continue; const q = (dx * dx) / (p.r * p.r) + (dy * dy) / (p.r * p.r * 0.55);
    if (q <= 1) return mul(col, Q(dy < -p.r * 0.22 ? 1.22 : dy > p.r * 0.3 ? 0.78 : 1) * p.t); const sy = dy - 1.2; if ((dx * dx) / (p.r * p.r * 1.1) + (sy * sy) / (p.r * p.r * 0.6) <= 1) c = mul(base, 0.66); } return c; }

// ------------------------------------------------------------ 큰 그림 1024: 자리마다 칠해요
const A = { floor: [0, 0, 512, 512], over: [512, 0, 512, 512], dirt: [0, 512, 256, 256], top: [256, 512, 256, 256], face: [512, 512, 512, 96], cliff: [512, 608, 512, 96], topf: [0, 768, 256, 256], sea: [256, 768, 256, 256], step: [512, 704, 512, 64] };
const put = () => {};   // mk_tiles3.js 가 갈아 끼워요
const none = () => [0, 0, 0, 0];

// ------------------------------------------------------------ 바닥
function rock(S, o = {}) {   // 울퉁불퉁한 자연 바위
  const W = o.W || 512, s = o.s || 5, lvN = o.lv ?? 5.2, k = W / 512, peb = scatter(Math.round((o.peb ?? 46) * k * k), W, W, 40 + s, 1, 3.2), n = v => Math.max(2, Math.round(v * k));
  const ht = (x, y) => N(x, y, W, W, n(6), n(8), s) * 0.5 + N(x, y, W, W, n(15), n(21), s + 1) * 0.32 + N(x, y, W, W, n(37), n(52), s + 2) * 0.14 + N(x, y, W, W, n(90), n(118), s + 3) * 0.04;
  const L = new Int8Array(W * W); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) L[y * W + x] = Math.floor(ht(x, y) * lvN + 0.1);
  const lv = (x, y) => L[mod(y, W) * W + mod(x, W)];
  return (x, y) => {
    const l = lv(x, y), h = N(x, y, W, W, n(5), n(6), 12 + s), g = N(x, y, W, W, n(60), n(74), 9 + s) * 0.55 + N(x, y, W, W, n(150), n(170), 10 + s) * 0.45;
    let f = 0.9 + (l - 2) * 0.05 + clamp((ht(x + 1.5, y + 2) - ht(x - 1.5, y - 2)) * (o.bump ?? 3.4), -0.2, 0.2);
    const up1 = lv(x - 1, y - 1), dn1 = lv(x + 1, y + 1), sh = Math.max(lv(x - 1, y - 2), lv(x - 2, y - 3)), br = N(x, y, W, W, n(21), n(27), 19 + s) > 0.4;
    if (up1 < l && br) f *= 1 + 0.16 * (o.edge ?? 1); else if (sh > l && br) f *= 1 - 0.26 * (o.edge ?? 1); else if (dn1 > l) f *= 0.95; else if (g > 0.68) f *= 1.06; else if (g < 0.32) f *= 0.93;
    const q = Math.abs(N(x, y, W, W, n(11), n(13), 15 + s) + (N(x, y, W, W, n(60), n(70), 16 + s) - 0.5) * 0.12 - 0.5), m = N(x, y, W, W, n(8), n(8), 17 + s);
    if (m > (o.crack ?? 0.6) && q < 0.012) f *= 0.56; else if (m > (o.crack ?? 0.6) && q < 0.024) f *= 1.05;
    return pebbles(peb, W, W, x, y, mul(S.peb || S.face, 0.84), mul(lerp(S.cool, S.warm, clamp((h - 0.3) * 2, 0, 1)), Q(f)));
  };
}
function fine(col, o = {}) {   // 흙·재·모래·눈: 고운 바닥
  const s = o.s || 1, a = o.amp ?? 1, peb = o.peb ? scatter(o.peb, 256, 256, 60 + s, 1, 2.4) : [];
  return (x, y) => { const W = 256, g = N(x, y, W, W, 9, 11, s) * 0.45 + N(x, y, W, W, 26, 32, s + 1) * 0.35 + N(x, y, W, W, 70, 80, s + 2) * 0.2; let f = g > 0.64 ? 1 + 0.09 * a : g > 0.56 ? 1 + 0.045 * a : g < 0.34 ? 1 - 0.12 * a : g < 0.42 ? 1 - 0.055 * a : 1;
    if (H(x, y, s + 4) < (o.speck ?? 0.006)) f *= o.sp ?? 0.8; const c = mul(col, Q(f)); return peb.length ? pebbles(peb, W, W, x, y, o.pc, c) : c; };
}
function slabs(S, o) {   // 판석: 크기 w×h, 이음매·모서리 빛·깨진 자리
  const W = o.W || 512, w = o.w, h = o.h, nx = W / w, ny = W / h, s = o.s || 3;
  return (x, y) => {
    const j = Math.floor(y / h), off = o.bond ? (mod(j, 2) * w) / 2 : 0, i = Math.floor((x + off) / w), mi = mod(i, nx), mj = mod(j, ny), X = mod(x + off, w), Y = mod(y, h), id = H(mi, mj, s), id2 = H(mi, mj, s + 1);
    const g = N(x, y, W, W, W / 8, W / 7, s + 2) * 0.6 + N(x, y, W, W, W / 3.5, W / 3, s + 3) * 0.4, ew = (N(x, y, W, W, W / 6, W / 6, s + 4) - 0.35) * 3.2;
    const el = X, et = Y, er = w - 1 - X, eb = h - 1 - Y, m = Math.min(el, et, er, eb); let c = lerp(S.cool, S.warm, clamp(id * 0.7 + N(x, y, W, W, 4, 5, s + 5) * 0.5 - 0.1, 0, 1)), f = 0.9 + id2 * 0.17;
    if (g > 0.66) f *= 1.05; else if (g < 0.33) f *= 0.94;
    const corner = Math.min(el + et, er + et, el + eb, er + eb), cr = H(mi, mj, s + 6), broke = corner < cr * cr * 11 + (g - 0.5) * 4 && cr > 0.45;
    if (m < 1 + Math.max(0, ew * 0.5)) return mul(S.seam, Q(0.9 + g * 0.25)); if (broke) return mul(S.seam, Q(1.15 + g * 0.5));
    if (o.mark) { const k = o.mark(X, Y, mi, mj, w, h, g); if (k) return mul(typeof k === 'number' ? c : k, typeof k === 'number' ? Q(f * k) : 1); }
    if (et < 2.2 + ew * 0.4 || el < 2) f *= 1.17; else if (eb < 2.4 || er < 2.2) f *= 0.8;
    const q = Math.abs(N(x, y, W, W, W / 26, W / 24, s + 7) + (N(x, y, W, W, W / 8, W / 8, s + 8) - 0.5) * 0.16 - 0.5); if (H(mi, mj, s + 9) < (o.crack ?? 0.3)) { if (q < 0.02) f *= 0.55; else if (q < 0.045) f *= 1.08; }
    return mul(c, Q(f));
  };
}
// ------------------------------------------------------------ 벽 앞면 512×96
function crag(S, o = {}) {   // 바위 덩어리
  const W = 512, Hh = 96, s = o.s || 71, nx = o.nx || 21, ny = o.ny || 2;
  return (x, y) => {
    const wx = x + (N(x, y, W, Hh, 34, 7, s + 5) - 0.5) * 9 + (N(x, y, W, Hh, 120, 22, s + 6) - 0.5) * 2.4, wy = y + (N(x, y, W, Hh, 34, 7, s + 7) - 0.5) * 8;
    const c = cells(wx, wy, W, Hh, nx, ny, s, { sy: o.sy ?? 0.62, wt: o.wt ?? 9, box: o.box ?? 0.3, jit: 0.85 }), g = N(x, y, W, Hh, 64, 12, s + 9) * 0.6 + N(x, y, W, Hh, 150, 30, s + 10) * 0.4;
    let col = lerp(S.face, S.face2, clamp(c.id * 0.9, 0, 1)), f = 0.9 + H(c.a, c.b, 22) * 0.16;
    const ridge = c.u * 1.15 + c.v * 0.55 + (N(x, y, W, Hh, 52, 10, s + 14) - 0.5) * 0.5 - (H(c.a, c.b, 23) - 0.5) * 0.5, w = 0.9 + N(x, y, W, Hh, 46, 9, s + 12) * 1.3, topp = -c.v + (N(x, y, W, Hh, 60, 12, s + 15) - 0.5) * 0.22;
    if (S.snow && topp > (o.snow ?? 0.3) && c.l > -0.1) return mul(S.snow, Q(topp > (o.snow ?? 0.3) + 0.05 ? 1 : 0.78));
    if (c.e < w) f *= N(x, y, W, Hh, 40, 7, s + 18) > 0.42 ? 0.46 : 0.76; else if (c.e < w + 1.5 && c.l > 0.3) f *= 1.34; else if (topp > 0.3 && c.l > 0) f *= 1.17; else if (ridge > 0.2) f *= ridge > 0.52 ? 0.68 : 0.8; else if (ridge > 0.13) f *= 1.1; else if (g > 0.7) f *= 1.07; else if (g < 0.3) f *= 0.92;
    return mul(col, Q(f));
  };
}
function pillars(S, o = {}) {   // 주상절리: 세로 돌기둥
  const W = 512, Hh = 96, n = o.n || 40, w = W / n, s = o.s || 7;
  return (x, y) => {
    const sx = x + (N(x, y, W, Hh, 18, 2, s) - 0.5) * 3, i = Math.floor(sx / w), u = sx / w - i, mi = mod(i, n), id = H(mi, 1, s), g = N(x, y, W, Hh, 128, 12, s + 1), a = 0.28 + id * 0.12, b = 0.7 + H(mi, 2, s) * 0.12;
    let f = (u < a ? 1.16 : u < b ? 0.94 : 0.66) * (0.86 + id * 0.26); if (u < 0.09) f = 0.42; else if (Math.abs(u - a) < 0.06) f *= 1.16;
    const L = 26 + H(mi, 3, s) * 22, yy = y + H(mi, 4, s) * 60, m = mod(yy, L); const jy = m + (u - 0.5) * 3 * (H(mi, 5, s) - 0.5) * 2; if (jy < 1.1) f *= 0.5; else if (jy < 2.4) f *= 1.22;
    if (H(mi, Math.floor(yy / L), s + 6) < 0.16) f *= 0.8; if (g > 0.72) f *= 1.06; else if (g < 0.26) f *= 0.92;
    return mul(lerp(S.face, S.face2, H(mi, 7, s)), Q(f));
  };
}
function blocks(S, o = {}) {   // 큰 돌 쌓은 벽 + 기둥 + 무늬 띠
  const W = 512, Hh = 96, rows = o.rows || [20, 26, 26, 24], s = o.s || 9, pw = o.pw ?? 24, pe = o.pe ?? 128;
  return (x, y) => {
    let r = 0, y0 = 0; while (r < rows.length - 1 && y >= y0 + rows[r]) y0 += rows[r++]; const h = rows[r], Y = y - y0, bw = o.bw || 42.6667, off = r % 2 ? bw / 2 : 0, nb = Math.round(W / bw), i = Math.floor((x + off) / bw), X = mod(x + off, bw), mi = mod(i, nb), id = H(mi, r, s), g = N(x, y, W, Hh, 90, 18, s + 1) * 0.6 + N(x, y, W, Hh, 180, 36, s + 2) * 0.4;
    let c = lerp(S.face, S.face2, id), f = 0.92 + H(mi, r, s + 3) * 0.16; if (g > 0.68) f *= 1.07; else if (g < 0.32) f *= 0.92;
    const px = mod(x + pw / 2, pe); if (pw && px < pw) {   // 기둥
      const u = px / pw; f = (u < 0.08 || u > 0.94 ? 0.44 : u < 0.3 ? 1.24 : u < 0.66 ? 1.02 : 0.72) * (g > 0.68 ? 1.05 : g < 0.32 ? 0.94 : 1); if (y < 7 || y > 86) { f = (u < 0.94 ? 1.2 : 0.6) * (y % 7 < 1 ? 0.6 : 1); } else if (Math.floor(px) % 5 === 0 && u > 0.12 && u < 0.9) f *= 0.8; return mul(lerp(S.face, S.warm || S.face, 0.4), Q(f));
    }
    if (px < pw + 5) f *= 0.62;   // 기둥 그늘
    if (r === 0 && o.frieze) { const k = o.frieze(mod(x, W), Y, h, g); if (k) return typeof k === 'number' ? mul(c, Q(f * k)) : k; }
    const er = bw - 1 - X, eb = h - 1 - Y, cr = H(mi, r, s + 4); if (X < 1 || Y < 1) return mul(c, 0.42); if (cr > 0.72 && Math.min(X, er) + Math.min(Y, eb) < 7 * cr + (g - 0.5) * 5) return mul(c, Q(0.5 + g * 0.2));
    if (Y < 2.4) f *= 1.22; else if (X < 2.4) f *= 1.1; else if (eb < 2) f *= 0.74; else if (er < 2) f *= 0.8;
    const q = Math.abs(N(x, y, W, Hh, 26, 5, s + 6) - 0.5); if (id > 0.62 && q < 0.02) f *= 0.56;
    return mul(c, Q(f));
  };
}
function strata(P, o = {}) {   // 가로로 쌓인 지층 + 세로 물골. P = 층 색
  const W = 512, Hh = 96, s = o.s || 4, th = o.th || [9, 5, 13, 7, 4, 11, 8, 6, 14, 7, 12];
  return (x, y) => {
    const gul = N(x, y, W, Hh, 15, 1, s) * 0.55 + N(x, y, W, Hh, 34, 2, s + 1) * 0.3 + N(x, y, W, Hh, 80, 5, s + 2) * 0.15, gl = N(x + 3, y, W, Hh, 15, 1, s) * 0.55 + N(x + 3, y, W, Hh, 34, 2, s + 1) * 0.3 + N(x + 3, y, W, Hh, 80, 5, s + 2) * 0.15;
    const wy = clamp(y + (gul - 0.5) * 9 + (N(x, y, W, Hh, 60, 4, s + 3) - 0.5) * 2, 0, 95.9); let i = 0, y0 = 0; while (wy >= y0 + th[i % th.length]) y0 += th[i++ % th.length]; const Y = wy - y0, h = th[i % th.length], g = N(x, y, W, Hh, 120, 24, s + 4);
    let f = 0.94 + clamp((gl - gul) * 5.5, -0.34, 0.26); const wear = N(x, y, W, Hh, 40, 10, s + 5) > 0.33; if (Y < 1.3 && wear) f *= 1.26; else if (Y > h - 1.6 && wear) f *= 0.6; else if (g > 0.7) f *= 1.06; else if (g < 0.28) f *= 0.93;
    if (gul < 0.27) f *= 0.72; return mul(P[i % P.length], Q(f));
  };
}
function lines(W, h, list) { const a = new Float32Array(W * h), dot = (x, y, v) => { const i = mod(Math.round(y), h) * W + mod(Math.round(x), W); a[i] = Math.max(a[i], v); }; const line = (x0, y0, x1, y1, v0, v1) => { const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1) * 1.3); for (let i = 0; i <= n; i++) { const t = i / n; dot(mix(x0, x1, t), mix(y0, y1, t), mix(v0, v1, t)); } }; list(line, dot); return (x, y) => a[mod(y, h) * W + mod(x, W)]; }
function cracks(W, n, len, s) {   // 얼음 금: 꺾이며 뻗고 가지를 쳐요
  return lines(W, W, line => { const go = (x, y, an, l, v, d, k) => { while (l > 0) { const st = 6 + H(k, d, s) * 16; an += (H(k, d, s + 1) - 0.5) * 0.9; const x1 = x + Math.cos(an) * st, y1 = y + Math.sin(an) * st * 0.62; line(x, y, x1, y1, v, v * 0.94); if (H(k, d, s + 2) < 0.34 && d < 90) go(x1, y1, an + (H(k, d, s + 3) < 0.5 ? 0.9 : -0.9), l * 0.45, v * 0.72, d + 31, k + 7); x = x1; y = y1; v *= 0.94; l -= st; d++; k += 3; } }; for (let i = 0; i < n; i++) { const x = H(i, 1, s) * W, y = H(i, 2, s) * W, an = H(i, 3, s) * 6.283; go(x, y, an, len * (0.5 + H(i, 4, s)), 1, 0, i * 100); go(x, y, an + 2.6 + H(i, 5, s), len * 0.6, 1, 0, i * 100 + 50); } });
}
module.exports = { png, H, mod, clamp, mix, sm, step, N, cells, Q, mul, lerp, scatter, pebbles, put, none, rock, fine, slabs, crag, pillars, blocks, strata, lines, cracks, A };

