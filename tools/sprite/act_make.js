// 자세 그림(8방향 한 장, 하늘색 배경) → 게임용 한 장 art/heroes/<이름>_act.png + data/h2meta.json 의 <이름>.v2.act
// 쓰는 법: node tools/sprite/act_make.js trk          (설정은 tools/sprite/act_list.json)
// 그다음 godot --headless --path . --import
// 칸 순서: 윗줄 오른쪽·오른쪽아래·앞·왼쪽아래 / 아랫줄 왼쪽·왼쪽위·뒤·오른쪽위 (게임 방향 번호 0~7 과 같아요)
const P = require('./png.js'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..', '..'), SRC = path.join(root, 'docs/영웅_모션/확인사진/');
const cfgAll = JSON.parse(fs.readFileSync(path.join(__dirname, 'act_list.json'), 'utf8'));
const mp = path.join(root, 'data/h2meta.json'), meta = JSON.parse(fs.readFileSync(mp, 'utf8'));

// 배경 지우기: 바깥에서 이어진 하늘색 + 활시위 사이처럼 갇힌 하늘색. 테두리는 섞인 만큼만 투명하게
// hole = 갇힌 하늘색을 어디까지 지울지 [시작, 번짐, 1이면 안쪽 섞인 색도 정리]
function key(im, hole = [165, 115]) {
  const { w, h, px } = im, n = w * h, t = new Uint8Array(n), bg = new Uint8Array(n);
  for (let i = 0; i < n; i++) t[i] = Math.max(0, Math.min(px[i * 4 + 1], px[i * 4 + 2]) - px[i * 4]);
  for (let y = 1340; y < 1460; y++) for (let x = 2505; x < 2640; x++) t[y * w + x] = 255;   // 제미나이 표시
  const st = new Int32Array(n); let sp = 0;
  const flood = (i, th) => { let c = 0; const s0 = sp; if (bg[i] || t[i] < th) return; bg[i] = 1; st[sp++] = i; while (sp > s0) { const q = st[--sp], x = q % w; c++; for (const r of [x ? q - 1 : -1, x < w - 1 ? q + 1 : -1, q - w, q + w]) if (r >= 0 && r < n && !bg[r] && t[r] >= th) { bg[r] = 1; st[sp++] = r; } } return c; };
  for (let x = 0; x < w; x++) { flood(x, 120); flood((h - 1) * w + x, 120); }
  for (let i = 0; i < n; i++) if (!bg[i] && t[i] > hole[0]) flood(i, hole[1]);
  const near = new Uint8Array(n);   // 배경에서 3픽셀 안쪽까지가 테두리
  for (let k = 1; k <= 3; k++) for (let i = w; i < n - w; i++) if (!bg[i] && !near[i]) for (const r of [i - 1, i + 1, i - w, i + w]) if (k === 1 ? bg[r] : near[r] === k - 1) { near[i] = k; break; }
  for (let i = 0; i < n; i++) {
    const q = i * 4;
    if (bg[i]) { px[q] = px[q + 1] = px[q + 2] = px[q + 3] = 0; continue; }
    if (!near[i] && !(hole[2] && t[i] > 24)) continue;
    const a = Math.max(0, Math.min(1, 1 - Math.max(0, t[i] - 12) / 235));
    if (a < .08) { px[q + 3] = 0; continue; }
    px[q] = Math.min(255, px[q] / a);
    for (const c of [1, 2]) px[q + c] = Math.max(0, Math.min(255, (px[q + c] - (1 - a) * 255) / a));
    px[q + 3] = Math.round(a * 255);
  }
}
// 넓이 평균으로 줄이기 (투명한 곳의 색이 섞이지 않게)
function shrink(im, x0, y0, sw, sh, k) {
  const w = Math.max(1, Math.round(sw * k)), h = Math.max(1, Math.round(sh * k)), o = Buffer.alloc(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const ax = x / k, bx = (x + 1) / k, ay = y / k, by = (y + 1) / k; let r = 0, g = 0, b = 0, a = 0, s = 0;
    for (let j = Math.floor(ay); j < by; j++) for (let i = Math.floor(ax); i < bx; i++) {
      const X = x0 + i, Y = y0 + j; const v = (Math.min(bx, i + 1) - Math.max(ax, i)) * (Math.min(by, j + 1) - Math.max(ay, j)); s += v;
      if (X < 0 || Y < 0 || X >= im.w || Y >= im.h) continue;
      const q = (Y * im.w + X) * 4, m = v * im.px[q + 3]; a += m; r += m * im.px[q]; g += m * im.px[q + 1]; b += m * im.px[q + 2];
    }
    const q = (y * w + x) * 4; if (a > 0) { o[q] = r / a; o[q + 1] = g / a; o[q + 2] = b / a; o[q + 3] = Math.round(a / s); }
  }
  return { w, h, px: o };
}
function flip(f) { const o = Buffer.alloc(f.px.length); for (let y = 0; y < f.h; y++) for (let x = 0; x < f.w; x++) f.px.copy(o, (y * f.w + f.w - 1 - x) * 4, (y * f.w + x) * 4, (y * f.w + x) * 4 + 4); return { ...f, px: o, ax: f.w - f.ax }; }

for (const name of process.argv.slice(2)) {
  const cfg = cfgAll[name], v2 = meta[name].v2, frames = {};
  // 기준: 지금 게임 그림에서 똑바로 선 키 (h2meta 의 대기 그림)
  const old = P.read(path.join(root, 'art/heroes', v2.tex + '.png')); let tall = 0;
  for (const d of [0, 2, 4, 6]) { const f = v2.i8[d][0]; let top = 1e9, bot = 0; for (let y = 0; y < f[3]; y++) for (let x = 0; x < f[2]; x++) if (old.px[((f[1] + y) * old.w + f[0] + x) * 4 + 3] > 128) { top = Math.min(top, y); bot = Math.max(bot, y); } tall += (bot - top + 1) / 4; }
  const ref = P.read(path.join(root, 'docs/영웅_모션/시작그림', cfg.ref)); key(ref, cfg.hole); let rt = 0;
  for (const d of [0, 2, 4, 6]) { let top = 1e9, bot = 0; for (let y = 0; y < 756; y++) for (let x = 0; x < 672; x++) if (ref.px[(((d >> 2) * 756 + y) * ref.w + (d % 4) * 672 + x) * 4 + 3] > 128) { top = Math.min(top, y); bot = Math.max(bot, y); } rt += (bot - top + 1) / 4; }
  const K = tall / rt * (cfg.k || 1); console.log(name, '게임 키', tall.toFixed(0), '기준 그림 키', rt.toFixed(0), '배율', K.toFixed(3));
  for (const [pn, p] of Object.entries(cfg.p)) {
    const im = P.read(SRC + p.f); key(im, cfg.hole); const L = [], k = K * (p.k || 1);
    const B = [];
    for (let d = 0; d < 8; d++) {
      const cx = (d % 4) * 672, cy = (d >> 2) * 756; let a = 1e9, b = -1, t = 1e9, u = -1;
      for (let y = 0; y < 756; y++) { let c = 0; for (let x = 0; x < 672; x++) if (im.px[((cy + y) * im.w + cx + x) * 4 + 3] > 100) { a = Math.min(a, x); b = Math.max(b, x); c++; } if (c > 1) { t = Math.min(t, y); u = Math.max(u, y); } }
      B.push([a, t, b, u]);
    }
    const base = [...B.map(q => q[3])].sort((x, y) => x - y)[p.low ? 6 : 3];   // 발바닥 높이: 여덟 칸의 가운데 값 (아래로 뻗은 무기에 속지 않게)
    for (let d = 0; d < 8; d++) {
      const [a, t, b, u] = B[d], cx = (d % 4) * 672, cy = (d >> 2) * 756; let sx = 0, sn = 0, mx = 0, mn = 0;
      const y1 = Math.min(base, u), y0 = Math.max(t, y1 - 45);
      for (let y = t; y <= u; y++) for (let x = a; x <= b; x++) if (im.px[((cy + y) * im.w + cx + x) * 4 + 3] > 100) { mx += x; mn++; if (y >= y0 && y <= y1) { sx += x; sn++; } }
      const feet = sn ? sx / sn : 336, mass = mx / mn, w = p.feet === undefined ? .5 : p.feet; const ax = feet * w + mass * (1 - w) + ((p.dx || [])[d] || 0) / k;
      const f = shrink(im, cx + a - 2, cy + t - 2, b - a + 5, u - t + 5, k); f.ax = (ax - a + 2) * k; f.ay = (base + 1 - t + 2) * k; L.push(f);
    }
    for (const [to, from] of Object.entries(p.flip || {})) L[to] = flip(L[from]);
    frames[pn] = L;
  }
  // 한 장에 모으기 (키 큰 것부터 줄 세우기)
  if (cfg.keep) {   // 있던 자세는 그대로 두고 새 자세만 더하기
    const T = P.read(path.join(root, 'art/heroes', v2.act.tex + '.png'));
    for (const pn in v2.act.p) if (!frames[pn]) frames[pn] = v2.act.p[pn].map(([X, Y, w, h, ax, ay]) => { const o = Buffer.alloc(w * h * 4); for (let j = 0; j < h; j++) T.px.copy(o, j * w * 4, ((Y + j) * T.w + X) * 4, ((Y + j) * T.w + X + w) * 4); return { w, h, px: o, ax, ay }; });
  }
  const all = []; for (const pn in frames) frames[pn].forEach((f, d) => all.push([pn, d, f])); all.sort((a, b) => b[2].h - a[2].h);
  const W = 1536; let x = 1, y = 1, row = 0; for (const q of all) { const f = q[2]; if (x + f.w + 2 > W) { x = 1; y += row + 2; row = 0; } f.X = x; f.Y = y; x += f.w + 2; row = Math.max(row, f.h); }
  const H = y + row + 1, out = { w: W, h: H, px: Buffer.alloc(W * H * 4) };
  for (const [, , f] of all) for (let j = 0; j < f.h; j++) f.px.copy(out.px, ((f.Y + j) * W + f.X) * 4, j * f.w * 4, (j + 1) * f.w * 4);
  P.write(path.join(root, 'art/heroes', name + '_act.png'), out);
  v2.act = { tex: name + '_act', p: Object.fromEntries(Object.entries(frames).map(([k, L]) => [k, L.map(f => [f.X, f.Y, f.w, f.h, Math.round(f.ax), Math.round(f.ay)])])) };
  console.log(name + '_act.png', W, 'x', H, '자세', Object.keys(frames).length);
}
fs.writeFileSync(mp, JSON.stringify(meta));
