// 맵 바닥·벽 그림 만들기 (1점 = 화면 2px). 모두 사방으로 이어지는 그림이에요
//   node tools/sprite/mk_tiles.js cave   → art/field/cave/t_floor·t_dirt·t_face·t_top·t_web·t_fweb.png + art/field/t_noise.png
// 게임(shaders/field2.gdshader)은 여섯 장을 모은 t_all.png 만 읽어요
const path = require('path'), png = require('./png.js'), R = path.join(__dirname, '../../art/field/');
const U = v => v >>> 0;
const H = (x, y, s = 0) => { let h = U(Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)); h = U(Math.imul(h ^ (h >>> 13), 1274126177)); return U(h ^ (h >>> 16)) / 4294967296; };
const mod = (a, n) => ((a % n) + n) % n, clamp = (v, a, b) => Math.max(a, Math.min(b, v)), mix = (a, b, t) => a + (b - a) * t;
const sm = t => t * t * (3 - 2 * t), step = (a, b, x) => sm(clamp((x - a) / (b - a), 0, 1));
// 이어지는 노이즈: 가로 nx칸 · 세로 ny칸
const N = (x, y, W, Hh, nx, ny, s) => { const fx = x / W * nx, fy = y / Hh * ny, i = Math.floor(fx), j = Math.floor(fy), u = sm(fx - i), v = sm(fy - j), g = (a, b) => H(mod(a, nx), mod(b, ny), s); return mix(mix(g(i, j), g(i + 1, j), u), mix(g(i, j + 1), g(i + 1, j + 1), u), v); };
// 돌 조각: 칸마다 점 하나. {e 이음매까지, id, l 가장 가까운 이음매가 빛 쪽인지, u·v 돌 안 자리}
function cells(x, y, W, Hh, nx, ny, s, o = {}) {
  const cw = W / nx, chh = Hh / ny, i = Math.floor(x / cw), j = Math.floor(y / chh), jit = o.jit ?? 0.72, wt = o.wt ?? 5; let a = [1e9], b = [1e9];
  for (let q = -2; q <= 2; q++) for (let p = -2; p <= 2; p++) {
    const ci = i + p, cj = j + q, mi = mod(ci, nx), mj = mod(cj, ny), sh = o.stag ? mod(cj, 2) * 0.5 : 0;
    const px = (ci + sh + 0.5 + (H(mi, mj, s) - 0.5) * jit) * cw, py = (cj + 0.5 + (H(mi, mj, s + 1) - 0.5) * jit) * chh, dx = (x - px), dy = (y - py) * (o.sy ?? 1);
    const d = Math.max(Math.abs(dx), Math.abs(dy)) * (o.box ?? 0.35) + Math.hypot(dx, dy) * (1 - (o.box ?? 0.35)) - H(mi, mj, s + 2) * wt, r = [d, px, py, H(mi, mj, s + 3), mi, mj];
    if (d < a[0]) { b = a; a = r; } else if (d < b[0]) b = r;
  }
  const nx2 = b[1] - a[1], ny2 = b[2] - a[2], L = Math.hypot(nx2, ny2) || 1;
  return { e: b[0] - a[0], id: a[3], l: (-nx2 * 0.45 - ny2 * 0.9) / L, u: (x - a[1]) / cw, v: (y - a[2]) / chh, a: a[4], b: a[5] };
}
const Q = f => Math.round(f / 0.055) * 0.055;   // 밝기를 단계로 끊어서 색 수를 줄여요 (픽셀아트 느낌)
function paint(w, h, f) { const px = Buffer.alloc(w * h * 4); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const c = f(x, y), i = (y * w + x) * 4; for (let k = 0; k < 3; k++) px[i + k] = clamp(Math.round(c[k]), 0, 255); px[i + 3] = c[3] === undefined ? 255 : clamp(Math.round(c[3] * 255), 0, 255); } return { w, h, px }; }
const mul = (c, f) => [c[0] * f, c[1] * f, c[2] * f], lerp = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];

const SKIN = { cave: { warm: [80, 73, 69], cool: [70, 69, 74], dirt: [57, 52, 51], face: [90, 83, 79], face2: [71, 67, 72], top: [45, 42, 47] } };

// 잔돌 하나씩: 자리·크기·그림자까지
function pebbles(list, W, Hh, x, y, col, base) {
  let c = base; for (const p of list) { const dx = mod(x - p.x + W / 2, W) - W / 2, dy = mod(y - p.y + Hh / 2, Hh) - Hh / 2, q = (dx * dx) / (p.r * p.r) + (dy * dy) / (p.r * p.r * 0.55);
    if (q <= 1) return mul(col, Q(dy < -p.r * 0.22 ? 1.22 : dy > p.r * 0.3 ? 0.78 : 1) * p.t); const sy = dy - 1.2; if ((dx * dx) / (p.r * p.r * 1.1) + (sy * sy) / (p.r * p.r * 0.6) <= 1) c = mul(base, 0.66); } return c; }
const scatter = (n, W, Hh, s, r0, r1) => { const o = []; for (let i = 0; i < n; i++) { const gx = H(i, 1, s) * W, gy = H(i, 2, s) * Hh; const k = 1 + Math.floor(H(i, 3, s) * 4); for (let j = 0; j < k; j++) o.push({ x: gx + (H(i, j, s + 4) - 0.5) * 22 * (j ? 1 : 0), y: gy + (H(i, j, s + 5) - 0.5) * 14 * (j ? 1 : 0), r: mix(r0, r1, H(i, j, s + 6) ** 2), t: 0.9 + H(i, j, s + 7) * 0.2 }); } return o; };

function make(k) {
  const S = SKIN[k], D = R + k + '/';
  { // 바닥 512: 울퉁불퉁한 자연 바위 (높낮이에 왼쪽 위에서 빛을 비추고, 큰 턱 몇 개만 층을 줘요) + 갈라진 금 + 잔돌
    const W = 512, peb = scatter(46, W, W, 40, 1, 3.2);
    const ht = (x, y) => N(x, y, W, W, 6, 8, 5) * 0.5 + N(x, y, W, W, 15, 21, 6) * 0.32 + N(x, y, W, W, 37, 52, 7) * 0.14 + N(x, y, W, W, 90, 118, 8) * 0.04;
    const L = new Int8Array(W * W); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) L[y * W + x] = Math.floor(ht(x, y) * 5.2 + 0.1);   // 큰 턱 몇 개만
    const lv = (x, y) => L[mod(y, W) * W + mod(x, W)];
    png.write(D + 't_floor.png', paint(W, W, (x, y) => {
      const l = lv(x, y), h = N(x, y, W, W, 5, 6, 12), g = N(x, y, W, W, 60, 74, 9) * 0.55 + N(x, y, W, W, 150, 170, 10) * 0.45;
      let col = lerp(S.cool, S.warm, clamp((h - 0.3) * 2, 0, 1)), f = 0.9 + (l - 2) * 0.05 + clamp((ht(x + 1.5, y + 2) - ht(x - 1.5, y - 2)) * 3.4, -0.2, 0.2);
      const up1 = lv(x - 1, y - 1), dn1 = lv(x + 1, y + 1), sh = Math.max(lv(x - 1, y - 2), lv(x - 2, y - 3));
      const br = N(x, y, W, W, 21, 27, 19) > 0.4;   // 턱도 군데군데 닳아 없어지게
      if (up1 < l && br) f *= 1.16; else if (sh > l && br) f *= 0.74; else if (dn1 > l) f *= 0.95;
      else if (g > 0.68) f *= 1.06; else if (g < 0.32) f *= 0.93;
      const q = Math.abs(N(x, y, W, W, 11, 13, 15) + (N(x, y, W, W, 60, 70, 16) - 0.5) * 0.12 - 0.5), m = N(x, y, W, W, 8, 8, 17);
      if (m > 0.6 && q < 0.012) f *= 0.56; else if (m > 0.6 && q < 0.024) f *= 1.05;
      return pebbles(peb, W, W, x, y, mul(S.face, 0.84), mul(col, Q(f)));
    }));
  }
  { // 흙 256
    const W = 256, peb = scatter(34, W, W, 60, 1, 2.4);
    png.write(D + 't_dirt.png', paint(W, W, (x, y) => {
      const g = N(x, y, W, W, 9, 11, 1) * 0.45 + N(x, y, W, W, 26, 32, 2) * 0.35 + N(x, y, W, W, 70, 80, 3) * 0.2; let f = g > 0.64 ? 1.09 : g > 0.56 ? 1.045 : g < 0.34 ? 0.88 : g < 0.42 ? 0.945 : 1;
      if (H(x, y, 4) < 0.006) f *= 0.8;
      return pebbles(peb, W, W, x, y, mul(S.face, 0.8), mul(S.dirt, Q(f)));
    }));
  }
  { // 바위벽 512×96: 큰 덩어리마다 윗면(밝음)·왼쪽 면·오른쪽 면(어두움)
    const W = 512, Hh = 96;
    png.write(D + 't_face.png', paint(W, Hh, (x, y) => {
      const wx = x + (N(x, y, W, Hh, 34, 7, 5) - 0.5) * 9 + (N(x, y, W, Hh, 120, 22, 6) - 0.5) * 2.4, wy = y + (N(x, y, W, Hh, 34, 7, 7) - 0.5) * 8;
      const c = cells(wx, wy, W, Hh, 21, 2, 71, { sy: 0.62, wt: 9, box: 0.3, stag: false, jit: 0.85 }), g = N(x, y, W, Hh, 64, 12, 9) * 0.6 + N(x, y, W, Hh, 150, 30, 10) * 0.4;
      let col = lerp(S.face, S.face2, clamp(c.id * 0.9, 0, 1)), f = 0.9 + H(c.a, c.b, 22) * 0.16;
      const ridge = c.u * 1.15 + c.v * 0.55 + (N(x, y, W, Hh, 52, 10, 14) - 0.5) * 0.5 - (H(c.a, c.b, 23) - 0.5) * 0.5, w = 0.9 + N(x, y, W, Hh, 46, 9, 12) * 1.3;
      const topp = -c.v + (N(x, y, W, Hh, 60, 12, 15) - 0.5) * 0.22;
      if (c.e < w) f *= N(x, y, W, Hh, 40, 7, 18) > 0.42 ? 0.46 : 0.76; else if (c.e < w + 1.5 && c.l > 0.3) f *= 1.34;
      else if (topp > 0.3 && c.l > 0) f *= 1.17; else if (ridge > 0.2) f *= ridge > 0.52 ? 0.68 : 0.8; else if (ridge > 0.13) f *= 1.1;
      else if (g > 0.7) f *= 1.07; else if (g < 0.3) f *= 0.92;
      if (c.e >= w && c.e < w + 1.3 && c.l < -0.35) f *= 0.8;
      return mul(col, Q(f));
    }));
  }
  { // 벽 윗면 256: 큰 바위가 어렴풋이
    const W = 256;
    png.write(D + 't_top.png', paint(W, W, (x, y) => {
      const wx = x + (N(x, y, W, W, 18, 18, 5) - 0.5) * 9, wy = y + (N(x, y, W, W, 18, 18, 7) - 0.5) * 8, c = cells(wx, wy, W, W, 4, 5, 90, { sy: 1.2, wt: 14 }), g = N(x, y, W, W, 22, 22, 9);
      const s = c.u * 0.8 + c.v * 0.9 + (N(x, y, W, W, 24, 24, 16) - 0.5) * 0.7;   // 통바위: 이음매 대신 넓은 면으로
      let f = 0.94 + c.id * 0.1; if (c.e < 1.1) f *= 0.76; else if (c.e < 2.6 && c.l > 0.2) f *= 1.12; else if (s < -0.22) f *= 1.1; else if (s > 0.34) f *= 0.86; if (g > 0.76) f *= 1.05;
      return mul(S.top, Q(f));
    }));
  }
  { // 바닥에 깔린 거미줄 512: 크고 작은 거미줄 + 길게 늘어진 가닥 (군데군데 끊겼어요)
    const W = 512, a = new Float32Array(W * W), dot = (x, y, v) => { const i = mod(Math.round(y), W) * W + mod(Math.round(x), W); a[i] = Math.max(a[i], v); };
    const line = (x0, y0, x1, y1, v0, v1, sx = 0, sy = 0) => { const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1) * 1.3); for (let i = 0; i <= n; i++) { const t = i / n, q = 4 * t * (1 - t); dot(mix(x0, x1, t) + sx * q, mix(y0, y1, t) + sy * q, mix(v0, v1, t)); } };
    [[92, 88, 62], [300, 60, 38], [430, 190, 70], [208, 232, 50], [66, 330, 44], [330, 372, 66], [190, 452, 36], [470, 430, 46]].forEach(([cx, cy, R], s) => {
      const n = 9 + (s % 3) * 2, rot = H(s, 1, 3) * 6.28, ray = []; for (let i = 0; i < n; i++) { const an = rot + (i + (H(i, s, 4) - 0.5) * 0.45) / n * 6.283, l = R * (0.72 + H(i, s, 5) * 0.6); ray.push([Math.cos(an), Math.sin(an) * 0.66, l]); line(cx, cy, cx + Math.cos(an) * l, cy + Math.sin(an) * 0.66 * l, 0.8, 0.12); }
      for (let r = 5, m = 0; r < R; r += 4 + m * 0.75, m++) for (let i = 0; i < n; i++) { const p = ray[i], q = ray[(i + 1) % n]; if (r > p[2] || r > q[2] || H(i, m, s + 20) < 0.08 + r / R * 0.4) continue; const v = 0.7 - 0.5 * r / R, x0 = cx + p[0] * r, y0 = cy + p[1] * r, x1 = cx + q[0] * r, y1 = cy + q[1] * r, k = 0.1; line(x0, y0, x1, y1, v, v, (cx - (x0 + x1) / 2) * k, (cy - (y0 + y1) / 2) * k); }
    });
    for (let i = 0; i < 16; i++) { const x = H(i, 7, 1) * W, y = H(i, 8, 1) * W, an = H(i, 9, 1) * 6.28, l = 40 + H(i, 10, 1) * 90; line(x, y, x + Math.cos(an) * l, y + Math.sin(an) * l * 0.6, 0.4, 0.1, 6, 5); }
    png.write(D + 't_fweb.png', paint(W, W, (x, y) => [206, 204, 200, a[y * W + x]]));
  }
  { // 벽에 늘어진 거미줄 512×56: 위에서 부채꼴로 퍼진 줄 + 가로 줄
    const W = 512, Hh = 56, a = new Float32Array(W * Hh), dot = (x, y, v) => { x = mod(Math.round(x), W); y = Math.round(y); if (y >= 0 && y < Hh) a[y * W + x] = Math.max(a[y * W + x], v); };
    const line = (x0, y0, x1, y1, v0, v1, sag = 0) => { const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1)) * 1.5; for (let i = 0; i <= n; i++) { const t = i / n; dot(mix(x0, x1, t), mix(y0, y1, t) + sag * 4 * t * (1 - t), mix(v0, v1, t)); } };
    [[60, 34, 1], [214, 46, 2], [300, 26, 3], [428, 40, 4]].forEach(([cx, len, s]) => {
      const rays = []; const n = 8; for (let i = 0; i <= n; i++) { const an = mix(0.06, 3.08, i / n) + (H(i, s, 1) - 0.5) * 0.14, L = len * (0.72 + H(i, s, 2) * 0.4) * (0.8 + 0.35 * Math.abs(Math.cos(an))); rays.push([Math.cos(an), Math.sin(an), L]); line(cx, 3, cx + Math.cos(an) * L, 3 + Math.sin(an) * L, 0.75, 0.28); }
      for (let r = 6, m = 0; r < len * 1.05; r += 4.5 + m * 0.7, m++) for (let i = 0; i < n; i++) { const p = rays[i], q = rays[i + 1]; if (r > p[2] || r > q[2] || H(i, m, s + 9) < 0.12) continue; line(cx + p[0] * r, 3 + p[1] * r, cx + q[0] * r, 3 + q[1] * r, 0.6 - r / 110, 0.6 - r / 110, -1.1); }
    });
    png.write(D + 't_web.png', paint(W, Hh, (x, y) => [206, 204, 198, a[y * W + x]]));
  }
}
{ // 넓게 섞는 데 쓰는 노이즈 256 (R 크게 · G 중간 · B 잘게 · A 아주 잘게)
  const W = 256; const px = Buffer.alloc(W * W * 4); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const i = (y * W + x) * 4; px[i] = 255 * (N(x, y, W, W, 6, 6, 1) * 0.7 + N(x, y, W, W, 14, 14, 2) * 0.3); px[i + 1] = 255 * (N(x, y, W, W, 16, 16, 3) * 0.7 + N(x, y, W, W, 37, 37, 4) * 0.3); px[i + 2] = 255 * N(x, y, W, W, 48, 48, 5); px[i + 3] = 255 * N(x, y, W, W, 96, 96, 6); }
  png.write(R + 't_noise.png', { w: W, h: W, px });
}
// 여섯 장을 한 장으로 (t_all.png 1024): 브라우저·휴대폰은 셰이더 하나가 그림을 16장까지만 쓸 수 있어서, 게임은 이 한 장만 읽어요
//   자리: 바닥 0,0 · 바닥 거미줄 512,0 · 흙 0,512 · 벽 윗면 256,512 · 바위벽 512,512 · 벽 거미줄 512,608
function pack(k) {
  const D = R + k + '/', o = { w: 1024, h: 1024, px: Buffer.alloc(1024 * 1024 * 4) };
  for (const [n, X, Y] of [['t_floor', 0, 0], ['t_fweb', 512, 0], ['t_dirt', 0, 512], ['t_top', 256, 512], ['t_face', 512, 512], ['t_web', 512, 608]]) {
    const m = png.read(D + n + '.png'); for (let y = 0; y < m.h; y++) m.px.copy(o.px, ((Y + y) * 1024 + X) * 4, y * m.w * 4, (y + 1) * m.w * 4);
  }
  png.write(D + 't_all.png', o);
}
for (const k of process.argv.slice(2)) { make(k); pack(k); console.log('만듦', k); }
