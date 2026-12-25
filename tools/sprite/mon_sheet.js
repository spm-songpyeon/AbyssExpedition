// 받은 8방향 그림(가로 4칸 × 세로 2줄) 여러 자세 → 게임용 시트 한 장 (가로 8방향 × 세로 자세)
//   node tools/sprite/mon_sheet.js [키…]      목록은 아래 LIST. art/enemies/<키>8.png 와 data/enemy_sprites.json 의 "pose" 를 써요
//   node tools/sprite/mon_sheet.js -m [키…]   재기만 (몸 크기·발 높이 비교)
// 줄 0 = 서 있기. 자세마다 몸통 크기를 서 있기에 맞추고, 몸통 가운데와 발 높이를 같은 자리에 둬요
const fs = require('fs'), path = require('path'), P = require('./png.js'), R = path.join(__dirname, '../../'), D = R + 'docs/몬스터_새그림/', G = n => D + '받은그림/Gemini_Generated_Image_' + n + '.png', S = n => D + '시작그림/' + n + '.png';
// walk: 걷기(뒤집어서 다음 걸음) · walk2: 다음 걸음 그림이 따로 있을 때 · atk: 공격 · 나머지는 보스 자세 이름. h = 서 있는 키(시트 px), fix = 방향이 틀린 칸 {칸: 뒤집어 쓸 칸}
const LIST = {
  gwar: { bg: 'c', h: 150, sc: 0.4, q: { leap: 1 }, p: { idle: S('Gemini_Generated_Image_e7533e821d1072ac'), walk: G('3c2f04d44438a8fb'), leap: G('64f0fe75307015af') } },
  gsham: { bg: 'c', h: 170, sc: 0.42, fix: { 4: 0 }, p: { idle: G('39ec019c1b1ebb36'), walk: G('965e263409a09a5a'), atk: G('6c284b59cd0c5970') } },
  fangsp: { bg: 'c', h: 176, sc: 0.42, p: { idle: S('큰 독니 거미 서있기'), walk: G('c0923b418c88a90e'), atk: G('0685875aac79cc16') } },
  cspider: { bg: 'c', h: 146, sc: 0.36, p: { idle: S('동굴거미 서있기'), atk: G('c3b940cab15fb9b6') } },
  spitter: { bg: 'c', h: 150, sc: 0.42, p: { idle: S('기준_독침거미'), walk: G('42577ae1fcdaac78'), atk: G('891f39124a70c6b9') } },
  bombsp: { bg: 'c', h: 150, sc: 0.38, p: { idle: S('폭탄거미'), walk: G('c273d9201c87c1eb') } },
  shellsp: { bg: 'c', h: 150, sc: 0.42, mel: ['', 'leap'], p: { idle: S('갑각거미'), walk: G('ca4e4ca80ed69b56'), leap: G('3c3cf4b57be89340') } },
  grak: { bg: 'g', h: 290, sc: 0.59, dy: 22, mel: ['crouch', 'dash'], scale: { crouch: 1.614, dash: 1.614, walk: 1.614, raise: 1.614 }, p: { idle: S('Gemini_Generated_Image_1028ace338cfda5e'), walk: G('22197a56cf4a137c'), crouch: G('2759566a6ab8249f'), dash: G('98c3bee374364c42'), raise: G('1901f7b0c724e82b') } },
  silk: { bg: 'g', h: 330, sc: 0.66, dy: 20, mel: ['stab', 'stab'], p: { idle: S('실케라'), walk: G('49ca97bb659787e6'), stab: G('cb82202fe4670d24'), cast: G('7a883d499840154c'), raise: G('dc02d1f084861c92') } },
  vold: { bg: 'g', h: 280, sc: 0.72, man: 1, mel: ['raise', 'slam'], scale: { walk: 1.72, walk2: 1.96, raise: 1.97, slam: 1.79 }, p: { idle: S('Gemini_Generated_Image_39cd6fd2d3a75ac9'), walk: G('717dc5a0773e2c3a'), walk2: G('b8a032a896bcd5bf'), raise: G('1b86ae1929cde8dc'), slam: G('3d7c6a521646ade4') } },
};
// 같은 체형을 색만 바꿔 쓰는 몬스터. f(빨, 초, 파) → 새 색
const lum = (r, g, b) => r * .35 + g * .5 + b * .15, mixc = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t), tone = (l, c, k = 1) => c.map(v => l * k * v);
const VAR = {
  huntsp: { from: 'cspider', sc: 0.36, f: (r, g, b) => { const l = lum(r, g, b); return l > 150 ? [r, g, b] : tone(l, [.92, 1.02, 1.22], 1.25); } },                                    // 사냥 거미: 잿빛
  babysp: { from: 'cspider', sc: 0.21, f: (r, g, b) => { const l = lum(r, g, b); return l > 150 ? [r, g, b] : tone(l, [1.5, 1.18, .74], 1.3); } },                                     // 새끼 거미: 모래색
  leadsp: { from: 'cspider', sc: 0.48, f: (r, g, b) => { const l = lum(r, g, b); return l > 150 ? [r, g, b] : tone(l, [1.9, .72, .6], 1.1); } },                                       // 무리 대장: 붉은색
  quillsp: { from: 'fangsp', sc: 0.33, f: (r, g, b) => { const l = lum(r, g, b); return l > 150 ? [r, g, b] : tone(l, [1.5, 1.2, .8], 1.45); } },                                      // 가시털: 모래색
  venomsp: { from: 'spitter', sc: 0.42, f: (r, g, b) => { const l = lum(r, g, b); return g > r * 1.08 && g > b ? [g * 1.35, g * 1.12, b * .45] : l > 160 ? [r, g, b] : tone(l, [.72, 1.5, .55], 1.35); } },   // 맹독: 초록 몸, 노란 독침
  boltsp: { from: 'gwar', sc: 0.3, f: (r, g, b) => { const l = lum(r, g, b); return r > b * 2.2 && r > 120 ? [90, Math.min(255, r * 1.02), 255] : l > 170 ? [r, g, b] : tone(l, [.62, .95, 1.75], 1.05); } },      // 번개: 푸른색
  silksp: { from: 'gsham', sc: 0.36, f: (r, g, b) => { const l = lum(r, g, b); return r > g * 1.7 && r > 110 ? [120 + l * .5, 170 + l * .3, 230] : r > b * 1.6 && r > 90 ? tone(l, [1.1, 1.1, 1.2], 1.2) : tone(l, [1.15, 1.15, 1.35], 1.5); } },   // 실뿜이: 흰색
  cocoon: { from: 'gsham', sc: 0.36, f: (r, g, b) => { const l = lum(r, g, b); return r > g * 1.7 && r > 110 ? [245, 150 + l * .2, 205] : r > b * 1.6 && r > 90 ? tone(l, [1.12, .9, 1.45]) : tone(l, [1.1, .9, 1.5], 1.5); } },            // 고치 돌보미: 연보라
};
module.exports = { LIST, VAR, G, S };
if (require.main !== module) return;
// ---- 배경 지우고 칸마다 몸 덩어리 찾기
function load(f, bg) {
  const m = P.read(f), CW = m.w / 4 | 0, CH = m.h / 2 | 0, A = new Float32Array(m.w * m.h);
  for (let i = 0; i < A.length; i++) { const q = i * 4, r = m.px[q], g = m.px[q + 1], b = m.px[q + 2], e = bg === 'g' ? g - Math.max(r, b) : Math.min(g, b) - r; let a = 1 - (e - 24) / 110; A[i] = a < 0 ? 0 : a > 1 ? 1 : a; if (m.px[q + 3] < 128) A[i] = 0;
    if (e > 0) { if (bg === 'g') m.px[q + 1] = Math.max(r, b); else { const t = A[i] >= 1 ? 0 : e; m.px[q + 1] = g - t; m.px[q + 2] = b - t; } } }
  const cells = [];
  for (let d = 0; d < 8; d++) {
    const x0 = (d % 4) * CW, y0 = (d / 4 | 0) * CH, seen = new Uint8Array(CW * CH); let big = [];
    for (let s = 0; s < seen.length; s++) { if (seen[s] || A[(y0 + (s / CW | 0)) * m.w + x0 + s % CW] < .5) continue; const st = [s], c = []; seen[s] = 1; while (st.length) { const p = st.pop(); c.push(p); const x = p % CW, y = p / CW | 0; for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) { const X = x + i, Y = y + j; if (X < 0 || Y < 0 || X >= CW || Y >= CH) continue; const n = Y * CW + X; if (!seen[n] && A[(y0 + Y) * m.w + x0 + X] >= .5) { seen[n] = 1; st.push(n); } } } if (c.length > big.length) big = c; }
    let a = 1e9, b = 0, c = 1e9, e = 0; const keep = new Uint8Array(CW * CH), on = new Uint8Array(CW * CH);
    for (const p of big) { const x = p % CW, y = p / CW | 0; on[p] = 1; a = Math.min(a, x); b = Math.max(b, x); c = Math.min(c, y); e = Math.max(e, y); for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) { const X = x + i, Y = y + j; if (X >= 0 && Y >= 0 && X < CW && Y < CH) keep[Y * CW + X] = 1; } }
    // 몸통 = 가장자리에서 멀리 떨어진 두꺼운 곳 (다리·칼은 얇아서 빠져요)
    const dt = new Int16Array(CW * CH); for (let y = 1; y < CH; y++) for (let x = 1; x < CW - 1; x++) { const p = y * CW + x; if (on[p]) dt[p] = Math.min(dt[p - 1], dt[p - CW], dt[p - CW - 1], dt[p - CW + 1]) + 1; }
    for (let y = CH - 2; y >= 0; y--) for (let x = CW - 2; x > 0; x--) { const p = y * CW + x; if (on[p]) dt[p] = Math.min(dt[p], dt[p + 1] + 1, dt[p + CW] + 1, dt[p + CW + 1] + 1, dt[p + CW - 1] + 1); }
    let mx = 0, sx = 0, sy = 0, sn = 0; for (const p of big) mx = Math.max(mx, dt[p]); for (const p of big) if (dt[p] > mx * .55) { sx += p % CW; sy += p / CW | 0; sn++; }
    cells.push({ x0, y0, a, b, c, e, keep, mx, bx: sx / sn, by: sy / sn, n: big.length, CW, CH });
  }
  return { m, A, cells };
}
const med = v => [...v].sort((p, q) => p - q)[v.length >> 1];
const child = process.argv.includes('-c'), arg = process.argv.slice(2).filter(x => x !== '-c'), only = arg[0] === '-m', keys = (only ? arg.slice(1) : arg).length ? (only ? arg.slice(1) : arg) : Object.keys(LIST);
if (!only && keys.length > 1) {   // 여러 마리: 네 갈래로 나눠서 (설정은 마지막에 한 번에)
  const { spawn } = require('child_process'), q = [...keys], out = {}; let on = 0;
  const go = () => { while (on < 4 && q.length) { const k = q.shift(), c = spawn(process.execPath, [__filename, k, '-c']); let s = ''; on++; c.stdout.on('data', d => s += d); c.stderr.on('data', d => process.stderr.write(d)); c.on('close', () => { on--; const m = s.match(/^CFG (.*)$/m); if (m) Object.assign(out, JSON.parse(m[1])); console.log(s.replace(/^CFG .*$/m, '').split('\n').filter(x => x && !/몸통 배율/.test(x)).join('\n')); go(); }); }
    if (!on && !q.length) { const f = R + 'data/enemy_sprites.json', c = JSON.parse(fs.readFileSync(f, 'utf8')); Object.assign(c, out); fs.writeFileSync(f, JSON.stringify(c, null, 1)); } };
  go(); return;
}
const cfgF = R + 'data/enemy_sprites.json', cfg = JSON.parse(fs.readFileSync(cfgF, 'utf8'));
for (const key of keys) {
  const L = LIST[key], ps = Object.entries(L.p).map(([n, f]) => ({ n, ...load(f, L.bg) })), base = ps[0];
  for (const p of ps) {
    if (L.fix) for (const k in L.fix) p.cells[k] = { ...p.cells[L.fix[k]], flip: 1 };
    p.r = (L.scale || {})[p.n] || med(base.cells.map((c, d) => c.mx / p.cells[d].mx));   // 몸통 두께로 크기 맞추기
    console.log(key, p.n.padEnd(6), '몸통 배율', p.r.toFixed(3), '몸통', p.cells.map(c => c.mx).join(' '), '키', p.cells.map(c => c.e - c.c + 1).join(' '), '발', p.cells.map(c => c.e).join(' '), '몸통가운데→발', p.cells.map(c => Math.round(c.e - c.by)).join(' '), '여백', Math.min(...p.cells.map(c => Math.min(c.a, c.CW - 1 - c.b, c.c, c.CH - 1 - c.e))));
  }
  if (only) continue;
  // 발 높이: 줄마다 서 있기와의 차이를 재서 하나로 맞춰요 (앞으로 내민 다리나 칼끝은 발보다 아래로 내려가도 돼요)
  for (const p of ps) for (const row of [0, 4]) { const df = [0, 1, 2, 3].map(i => p.cells[row + i].e - base.cells[row + i].e / p.r).sort((a, b) => a - b)[(L.q || {})[p.n] || 0]; for (let i = 0; i < 4; i++) p.cells[row + i].foot = p === base ? p.cells[row + i].e : df + base.cells[row + i].e / p.r; }
  const k0 = L.h / Math.max(...base.cells.map(c => c.e - c.c + 1)); let half = 0;
  for (const p of ps) p.cells.forEach((c, d) => { const k = k0 * p.r, b = base.cells[d]; c.k = k; if (c.flip) { c.ax = c.bx; } else c.ax = c.bx;
    // 옆: 몸통 가운데를 서 있기의 몸통 가운데와 같은 자리에 (서 있기는 그림 가운데 기준). 위아래: 발 높이
    const off = b.off ?? (b.off = L.man ? 0 : (b.bx - (b.a + b.b) / 2) * k0 * (b.flip ? -1 : 1)); c.off = off;
    const l = (c.flip ? c.b - c.ax : c.ax - c.a) * k - off, r = (c.flip ? c.ax - c.a : c.b - c.ax) * k + off; half = Math.max(half, l, r); p.up = Math.max(p.up || 0, (c.foot - c.c + 1) * k); p.dn = Math.max(p.dn || 0, (c.e - c.foot) * k); });
  const w = Math.ceil(half + 4) * 2, W = w * 8; let H = 0; for (const p of ps) { p.dn = Math.ceil(p.dn); p.h = Math.ceil(p.up) + 6 + p.dn; p.y = H; H += p.h; }   // 자세마다 줄 높이가 달라요 (칼을 치켜든 줄만 높게)
  const o = { w: W, h: H, px: Buffer.alloc(W * H * 4) };
  ps.forEach(p => p.cells.forEach((c, d) => { const { m, A, h, dn: dn1 } = p, k = c.k, CW = c.CW, CH = c.CH;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      let ux = (x - w / 2 - c.off) / k; if (c.flip) ux = -ux - 1 / k; ux += c.ax; const uy = c.foot + 1 - (h - 2 - dn1 - y) / k; let r = 0, g = 0, b = 0, s = 0, n = 0;
      for (let j = Math.floor(uy); j < uy + 1 / k; j++) for (let i = Math.floor(ux); i < ux + 1 / k; i++) { n++; if (i < 0 || j < 0 || i >= CW || j >= CH || !c.keep[j * CW + i]) continue; const f = (c.y0 + j) * m.w + c.x0 + i, al = A[f]; r += m.px[f * 4] * al; g += m.px[f * 4 + 1] * al; b += m.px[f * 4 + 2] * al; s += al; }
      const al = s / n; if (al < .12) continue; const q = ((p.y + y) * W + d * w + x) * 4; o.px[q] = r / s; o.px[q + 1] = g / s; o.px[q + 2] = b / s; o.px[q + 3] = Math.round(al * 255);
    } }));
  P.write(R + `art/enemies/${key}8.png`, o);
  const e = cfg[key] = cfg[key] || { src: `res://art/enemies/${key}8.png` }; e.sc = L.sc; if (L.dy) e.dy = L.dy; else delete e.dy; if (L.mel) e.mel = L.mel; else delete e.mel;
  // 그림자 폭: 서 있는 그림의 폭에 맞춰요 (칸은 공격 자세 때문에 더 넓어요)
  e.shw = Math.round(100 * 0.37 * Math.max(...base.cells.map(c => (c.b - c.a + 1) * c.k)) / w) / 100; e.pose = Object.fromEntries(ps.slice(1).map((p, i) => [p.n, i + 1])); e.rows = ps.map(p => [p.y, p.h, p.dn]);   // 줄마다 [시작, 높이, 발 아래로 내려간 만큼]
  const mine = { [key]: e };
  console.log(key, '칸', w, 'x', ps.map(p => p.h).join('·'), '그림', W + 'x' + H);
  for (const v in VAR) if (VAR[v].from === key) { const V = VAR[v], q = Buffer.from(o.px); for (let i = 0; i < q.length; i += 4) if (q[i + 3]) { const c = V.f(q[i], q[i + 1], q[i + 2]); for (let j = 0; j < 3; j++) q[i + j] = Math.max(0, Math.min(255, c[j])); }
    P.write(R + `art/enemies/${v}8.png`, { w: o.w, h: o.h, px: q }); const u = cfg[v]; u.sc = V.sc; delete u.dy; u.pose = e.pose; u.rows = e.rows; u.shw = e.shw; if (e.mel) u.mel = e.mel; else delete u.mel; mine[v] = u; console.log('  색 바꿈', v); }
  if (child) console.log('CFG ' + JSON.stringify(mine));
}
if (!only && !child) fs.writeFileSync(cfgF, JSON.stringify(cfg, null, 1));
