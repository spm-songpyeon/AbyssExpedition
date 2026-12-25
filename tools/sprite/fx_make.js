// 이펙트 원본(회색 배경, 가로 8칸 한 줄) → art/fx/<이름>.png (투명 배경, 가로 8칸)
// 쓰는 법: node tools/sprite/fx_make.js [이름…]   그다음 --import → node tools/sprite/fx_import.js → --import
// gain 클수록 단단하게(물건), 작을수록 비치게(빛) · mid 1이면 칸마다 가운데로 · th 배경으로 볼 문턱 · cuts 칸 경계를 손으로 · fade 위쪽을 흐리는 비율 · order 칸 순서
const P = require('./png.js'), fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..', '..'), SRC = path.join(root, '받은그림/');
const L = {
  sni_turret: { f: '1. 영웅/09. 저격수/4. 이펙트/저격수 E 포탑 (세워진 모습).png', gain: 6, th: .24, mid: 1, h: 200 },
  sni_charge: { f: '1. 영웅/09. 저격수/4. 이펙트/저격수 Q 기 모으기.png', gain: 1.9, mid: 1, h: 190 },
  trk_bless: { f: '1. 영웅/10. 추적자/4. 이펙트/추적자 R 집중 사격 시전 빛.png', gain: 1.7, mid: 1, h: 380, fade: .3 },
  trk_bind: { f: '1. 영웅/10. 추적자/4. 이펙트/추적자 E 올가미에 묶임.png', gain: 6, th: .26, mid: 1, h: 200 },
  bard_wings: { f: '1. 영웅/04. 바드/4. 이펙트/바드 조화 R 대합창 날개.png', gain: 1.9, mid: 1, h: 190, order: [1, 1, 2, 3, 4, 5, 6, 7] },
  ele_sword: { f: '1. 영웅/08. 원소술사/4. 이펙트/원소술사 비전 E 매직 크러시 검.png', gain: 2.4, th: .15, h: 280, cuts: { 4: 1366 } },
};
const names = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(L);
for (const nm of names) {
  const c = L[nm], file = c.f, im = P.read(SRC + file), { w, h, px } = im;
  // 배경색: 가로 64 · 세로 64 칸마다 가장자리 띠(위 1/8)로 재면 얼룩까지 따라가지 못해서, 위아래 빈 띠의 세로줄 평균을 써요
  const bg = new Float32Array(w * 3), T = Math.round(h * .12), cnt = new Float32Array(w);
  for (let x = 0; x < w; x++) for (let y = 0; y < T; y++) for (const Y of [y, h - 1 - y]) { if (x > w * .9 && Y > h * .85) continue; const q = (Y * w + x) * 4; for (let k = 0; k < 3; k++) bg[x * 3 + k] += px[q + k]; cnt[x]++; }
  for (let x = 0; x < w; x++) for (let k = 0; k < 3; k++) bg[x * 3 + k] /= cnt[x];
  const A = new Float32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    if (y > h * .88 && x > w * .92) continue;   // 제미나이 표시
    const q = (y * w + x) * 4; let a = 0;
    for (let k = 0; k < 3; k++) { const b = bg[x * 3 + k], v = px[q + k]; a = Math.max(a, v > b ? (v - b) / (255 - b) : (b - v) / b); }
    A[y * w + x] = Math.min(1, Math.max(0, a - (c.th || .1)) * c.gain);
  }
  // 떠다니는 얼룩 지우기: 둘레 7x7 평균이 아주 낮으면 버려요
  const S = new Float64Array((w + 1) * (h + 1)); for (let y = 0; y < h; y++) { let r = 0; for (let x = 0; x < w; x++) { r += A[y * w + x]; S[(y + 1) * (w + 1) + x + 1] = S[y * (w + 1) + x + 1] + r; } }
  const box = (x, y, R) => { const x0 = Math.max(0, x - R), x1 = Math.min(w, x + R + 1), y0 = Math.max(0, y - R), y1 = Math.min(h, y + R + 1); return (S[y1 * (w + 1) + x1] - S[y0 * (w + 1) + x1] - S[y1 * (w + 1) + x0] + S[y0 * (w + 1) + x0]) / ((x1 - x0) * (y1 - y0)); };
  const B = Float32Array.from(A); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * w + x; if (B[i] > 0 && B[i] < .5) B[i] *= Math.min(1, Math.max(0, box(x, y, 5) - .05) / .1); }
  // 칸 나누기: 이름뿐인 경계 가까이에서 가장 빈 세로줄
  const col = new Float64Array(w); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) col[x] += B[y * w + x];
  const cut = [0]; for (let k = 1; k < 8; k++) { const m = Math.round(k * w / 8); let bx = m, bv = 1e9; for (let x = m - 50; x <= m + 50; x++) { let v = 0; for (let j = -3; j <= 3; j++) v += col[x + j]; v += Math.abs(x - m) * .05; if (v < bv) { bv = v; bx = x; } } cut.push((c.cuts || {})[k] || bx); } cut.push(w);
  for (let k = 1; k < 8; k++) for (let j = -9; j <= 9; j++) for (let y = 0; y < h; y++) B[y * w + cut[k] + j] *= Math.abs(j) / 10;   // 칸 경계에서 빛이 네모나게 잘리지 않게
  const box8 = []; let top = 1e9, bot = 0;
  for (let k = 0; k < 8; k++) { let a = 1e9, b = 0; for (let x = cut[k]; x < cut[k + 1]; x++) for (let y = 0; y < h; y++) if (B[y * w + x] > .25) { a = Math.min(a, x); b = Math.max(b, x); top = Math.min(top, y); bot = Math.max(bot, y); } box8.push([a, b]); }
  const ord = c.order || [0, 1, 2, 3, 4, 5, 6, 7]; let half = 0; const mid = box8.map(([a, b], k) => c.mid ? (a + b) / 2 : (k + .5) * w / 8);
  for (const k of ord) half = Math.max(half, mid[k] - box8[k][0], box8[k][1] - mid[k]);
  half = Math.ceil(half) + 8; top = Math.max(0, top - 8); bot = Math.min(h - 1, bot + 8);
  const K = c.h / (bot - top + 1), cw = Math.ceil(half * 2 * K / 2) * 2, ch = c.h, o = { w: cw * 8, h: ch, px: Buffer.alloc(cw * 8 * ch * 4) };
  ord.forEach((k, n) => {
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
      const ax = mid[k] - half + x / K, bx = ax + 1 / K, ay = top + y / K, by = ay + 1 / K; let r = 0, g = 0, b = 0, a = 0, s = 0;
      for (let j = Math.floor(ay); j < by; j++) for (let i = Math.floor(ax); i < bx; i++) {
        s++; if (i < cut[k] || i >= cut[k + 1] || j < 0 || j >= h) continue; const q = j * w + i, al = B[q]; if (al <= .02) continue;
        const f = z => Math.max(0, Math.min(255, (px[q * 4 + z] - bg[i * 3 + z] * (1 - al)) / al)); a += al; r += al * f(0); g += al * f(1); b += al * f(2);
      }
      if (a <= 0) continue; let al = a / s; if (c.fade) al *= Math.min(1, (y / ch) / c.fade) ** 1.3;
      const t = (y * o.w + n * cw + x) * 4; o.px[t] = r / a; o.px[t + 1] = g / a; o.px[t + 2] = b / a; o.px[t + 3] = Math.round(al * 255);
    }
  });
  P.write(path.join(root, 'art/fx', nm + '.png'), o); console.log(nm, '칸', cw + 'x' + ch, '경계', cut.join(','), '왼쪽 끝 닿음', box8.map(q => q[0]).filter(v => v < 3).length);
}
