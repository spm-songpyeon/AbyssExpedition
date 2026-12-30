// 소환수 8방향 그림 만들기: 받은그림/소환수/<이름> - <자세>.png (2688x1512, 가로 4칸 x 세로 2줄)
//   → art/heroes/<id>.png + data/h2meta.json 의 <id> = {s, a:{dir:[8], w8:[[8],[8]], atk8:[8]}}
// 배경색(초록·하늘)과 재미나이의 흐린 별 표시를 지우고, 게임에 나오는 크기의 두 배로 줄여요.
// node tools/sprite/pet_make.js [skel lord scream golem]
const fs = require('fs'), path = require('path'), P = require('./png.js');
const root = path.join(__dirname, '..', '..'), D = path.join(root, '받은그림', '소환수');
const CW = 672, CH = 756, AX = 336;
// tall: 게임에서 보이는 키 · src: 그림 속 키 · foot: 위아래 줄의 발 높이 · mir: 다른 칸을 뒤집어 쓰는 칸
const PET = {
  skel: { n: '해골 궁수', tall: 43, src: 600, foot: [708, 697], w: ['걷기 (첫 발)', '걷기 (반대발)'] },
  lord: { n: '망령군주', tall: 54, src: 627, foot: [708, 697], w: ['걷기 (첫 발)', '걷기 (반대발)'], mir: { 7: 5 }, solo: { '공격': [6] } },   // 오른쪽 위 칸은 활이 등 뒤에 있어서 왼쪽 위 칸을 뒤집어요
  scream: { n: '영혼의 비명녀', tall: 57, src: 630, foot: [712, 702], w: [] },
  golem: { n: '용암 심장 골렘', tall: 75, src: 640, foot: [715, 701], w: ['걷기'], cyan: true },   // 반대발은 뒤집어서
};
const S = 0.5, SB = [2470, 1310, 2670, 1500];   // 별 표시가 있는 자리
const load = f => P.read(path.join(D, f + '.png'));
const bgOf = im => { const v = [[], [], []]; for (let x = 0; x < im.w; x += 9) for (const y of [2, im.h - 3]) for (let c = 0; c < 3; c++) v[c].push(im.px[(y * im.w + x) * 4 + c]); return v.map(a => a.sort((p, q) => p - q)[a.length >> 1]); };

// 별 표시의 짙기: 여러 장에서 같은 자리의 배경이 얼마나 하얘졌는지
function starMap(files) {
  const w = SB[2] - SB[0], h = SB[3] - SB[1], L = Array.from({ length: w * h }, () => []);
  for (const f of files) {
    const im = load(f), b = bgOf(im);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const i = ((SB[1] + y) * im.w + SB[0] + x) * 4, r = (im.px[i] - b[0]) / (255 - b[0]), q = (im.px[i + 2] - b[2]) / (255 - b[2]);
      if (im.px[i + 1] > 228 && Math.abs(r - q) < 0.1) L[y * w + x].push((r + q) / 2);
    }
  }
  const m = new Float32Array(w * h); let mx = 0;
  L.forEach((a, i) => { if (a.length) { a.sort((p, q) => p - q); const v = a[a.length >> 1]; m[i] = v > 0.03 ? Math.min(v, 0.9) : 0; mx = Math.max(mx, m[i]); } });
  console.log('별 표시 가장 짙은 곳', mx.toFixed(2));
  return { m, w, h };
}
function clean(im, cyan, star) {   // → 색(미리 곱함) + 투명도
  const { w, h, px } = im, bg = bgOf(im), key = (r, g, b) => cyan ? Math.min(g, b) - r : g - Math.max(r, b), kb = key(...bg);
  const o = new Float32Array(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = (y * w + x) * 4; let c = [px[i], px[i + 1], px[i + 2]];
    if (x >= SB[0] && x < SB[2] && y >= SB[1] && y < SB[3]) {
      const a = star.m[(y - SB[1]) * star.w + x - SB[0]];
      if (a > 0) c = c.map(v => Math.max(0, (v - 255 * a) / (1 - a)));
    }
    let a = 1 - Math.max(0, key(...c)) / kb;
    a = a < 0.14 ? 0 : a > 0.92 ? 1 : a;
    for (let k = 0; k < 3; k++) o[i + k] = Math.min(255, Math.max(0, (c[k] - (1 - a) * bg[k]) / (a || 1))) * a;
    if (a > 0) { if (cyan) { const lim = o[i] + 14 * a; if (Math.min(o[i + 1], o[i + 2]) > lim) { o[i + 1] = Math.min(o[i + 1], lim); o[i + 2] = Math.min(o[i + 2], lim); } } else o[i + 1] = Math.min(o[i + 1], Math.max(o[i], o[i + 2])); }
    o[i + 3] = a;
  }
  return { w, h, o };
}
function cell(sh, k, z, foot, flip, solo) {   // solo: 몸과 떨어진 조각은 모두 버려요 (머리 위에 떠 보이는 화살촉)
    // 한 칸을 z 배로 줄이고 (AX, 발)을 기준점으로
  const X = k % 4 * CW, Y = (k >> 2) * CH, F = foot[k >> 2], n = 1 / z;
  const L = Math.ceil(AX * z), R = Math.ceil((CW - AX) * z), T = Math.ceil(F * z), B = Math.ceil((CH - F) * z), W = L + R, H = T + B, px = new Float32Array(W * H * 4);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const x0 = AX + (x - L) * n, y0 = F + (y - T) * n; let s = [0, 0, 0, 0], t = 0;
    for (let v = Math.floor(y0); v < y0 + n; v++) { const wy = Math.min(v + 1, y0 + n) - Math.max(v, y0); if (v < 0 || v >= CH) { t += wy * n; continue; }
      for (let u = Math.floor(x0); u < x0 + n; u++) { const ww = wy * (Math.min(u + 1, x0 + n) - Math.max(u, x0)); t += ww; if (u < 0 || u >= CW) continue; const i = ((Y + v) * sh.w + X + u) * 4; for (let c = 0; c < 4; c++) s[c] += sh.o[i + c] * ww; } }
    const a = s[3] / t, A = Math.min(1, Math.max(0, (a - 0.28) / 0.42)), j = (y * W + (flip ? W - 1 - x : x)) * 4;
    if (A > 0) { for (let c = 0; c < 3; c++) px[j + c] = s[c] / s[3]; px[j + 3] = A * 255; }
  }
  // 외톨이 점 지우기: 이어진 덩어리가 6칸보다 작으면 없애요
  const seen = new Uint8Array(W * H);
  for (let i = 0; i < W * H; i++) if (px[i * 4 + 3] > 0 && !seen[i]) { const q = [i]; seen[i] = 1; for (let p = 0; p < q.length; p++) { const x = q[p] % W, y = (q[p] / W) | 0; for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) { const a = x + dx, b = y + dy, m = b * W + a; if (a >= 0 && b >= 0 && a < W && b < H && px[m * 4 + 3] > 0 && !seen[m]) { seen[m] = 1; q.push(m); } } } if (q.length < 6) for (const p of q) px[p * 4 + 3] = 0; }
  if (solo) { const id = new Int32Array(W * H), sz = [0]; for (let i = 0; i < W * H; i++) if (px[i * 4 + 3] > 0 && !id[i]) { const q = [i], n = sz.length; id[i] = n; for (let p = 0; p < q.length; p++) { const x = q[p] % W, y = (q[p] / W) | 0; for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) { const m = (y + dy) * W + x + dx; if (x + dx >= 0 && x + dx < W && y + dy >= 0 && y + dy < H && px[m * 4 + 3] > 0 && !id[m]) { id[m] = n; q.push(m); } } } sz.push(q.length); } const big = sz.indexOf(Math.max(...sz)); for (let i = 0; i < W * H; i++) if (id[i] !== big) px[i * 4 + 3] = 0; }
  let x0 = W, x1 = -1, y0 = H, y1 = -1; for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (px[(y * W + x) * 4 + 3] > 0) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  const w = x1 - x0 + 1, h = y1 - y0 + 1, b = Buffer.alloc(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) for (let c = 0; c < 4; c++) b[(y * w + x) * 4 + c] = Math.round(px[((y0 + y) * W + x0 + x) * 4 + c]);
  return { w, h, px: b, ax: (flip ? W - L : L) - x0, ay: T - y0 };
}
const MIR = [4, 3, 2, 1, 0, 7, 6, 5];
function make(id, star) {
  const p = PET[id], z = p.tall / S / p.src, rows = [], sheets = {};
  const get = pose => sheets[pose] = sheets[pose] || clean(load(`${p.n} - ${pose}`), p.cyan, star);
  const eight = (pose, flip) => Array.from({ length: 8 }, (_, d) => { let k = flip ? MIR[d] : d, f = !!flip; if (p.mir && p.mir[k] !== undefined) { k = p.mir[k]; f = !f; } return cell(get(pose), k, z, p.foot, f, p.solo && (p.solo[pose] || []).includes(d)); });
  rows.push(eight('서기')); for (const w of p.w) rows.push(eight(w)); if (p.w.length === 1) rows.push(eight(p.w[0], true)); rows.push(eight('공격'));
  let W = 0, H = 0; const fr = rows.map(r => { const hh = Math.max(...r.map(f => f.h)); let x = 0; const o = r.map(f => { const v = [x, H, f.w, f.h, f.ax, f.ay]; x += f.w + 2; return v; }); W = Math.max(W, x); H += hh + 2; return o; });
  const px = Buffer.alloc(W * H * 4); rows.forEach((r, i) => r.forEach((f, d) => { const [x, y] = fr[i][d]; for (let v = 0; v < f.h; v++) f.px.copy(px, ((y + v) * W + x) * 4, v * f.w * 4, (v + 1) * f.w * 4); }));
  const out = process.env.OUT || path.join(root, 'art', 'heroes'); P.write(path.join(out, id + '.png'), { w: W, h: H, px });
  const a = { dir: fr[0], atk8: fr[fr.length - 1] }; if (fr.length > 2) a.w8 = fr.slice(1, -1);
  console.log(id, W + 'x' + H, Math.round(fs.statSync(path.join(out, id + '.png')).size / 1024) + 'KB');
  return { s: S, a };
}
if (require.main === module) {
  const ids = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(PET);
  const star = starMap(fs.readdirSync(D).filter(f => f.endsWith('.png') && !f.startsWith('용암')).map(f => f.slice(0, -4)));
  const res = {}; for (const id of ids) res[id] = make(id, star);
  const mp = process.env.OUT ? path.join(process.env.OUT, 'pet_meta.json') : path.join(root, 'data', 'h2meta.json');
  const m = fs.existsSync(mp) ? JSON.parse(fs.readFileSync(mp, 'utf8')) : {}; Object.assign(m, res); fs.writeFileSync(mp, JSON.stringify(m));
  console.log('저장', mp);
}
