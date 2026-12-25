// 코드로 픽셀 그림 그리기 도구: 모양 하나마다 색 여섯 단계 + 테두리 (mk_merchant.js · mk_mimic.js 가 같이 써요)
const path = require('path'), png = require('./png.js');
const cl = (v, a, b) => Math.max(a, Math.min(b, v)), mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const hx = s => s.match(/../g).map(h => parseInt(h, 16));
const ramp = (...a) => a.map(hx);
const OUT = hx('1c0f1a');
const CLOAK = ramp('17131d', '221b2b', '30253b', '41324c', '55425d', '6e5870'), HOOD = ramp('120f18', '1e1826', '2d2337', '3f3049', '58445f', '786077'),
  LEA = ramp('2a1a16', '43291d', '603b26', '7f5232', '9f6d42', 'bf8d58'), SACK = ramp('3b2c22', '5a4430', '7a5f41', '9a7b54', 'b9986a', 'd3b685'),
  WOOL = ramp('3a1420', '5b1c28', '7e2a30', 'a03d3a', 'bd5a48', 'd68060'), IRON = ramp('23232b', '383a45', '545865', '757a88', '9ba0ac', 'c6cad0'),
  CLOTH = ramp('1c2a30', '27404a', '345a62', '47767a', '639690', '8ab8a8'), GOLD = ramp('4a2c10', '7a4a18', 'a87024', 'd29b38', 'f0c860', 'fff0a8'), SKIN = ramp('4a3030', '6a4640', '8c6252', 'a87c66', 'c0967c', 'd8b096');
const h2 = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
class Cv {
  constructor(w, h) { this.w = w; this.h = h; this.px = Buffer.alloc(w * h * 4); }
  set(x, y, c) { x |= 0; y |= 0; if (x < 0 || y < 0 || x >= this.w || y >= this.h) return; const i = (y * this.w + x) * 4; this.px[i] = cl(c[0], 0, 255); this.px[i + 1] = cl(c[1], 0, 255); this.px[i + 2] = cl(c[2], 0, 255); this.px[i + 3] = 255; }
  a(x, y) { return x < 0 || y < 0 || x >= this.w || y >= this.h ? 0 : this.px[(y * this.w + x) * 4 + 3]; }
  // f(x, y) = 0~1 밝기, 안이 아니면 -1 (deep 을 켜면 조금 0 아래로 내려간 값은 가장 어두운 색). 밝기는 색 여섯 단계로 끊어서 칠해요 (경계는 한 점씩 엇갈리게)
  shape(x0, y0, x1, y1, r, f, edge = 1) {
    x0 = Math.floor(x0); y0 = Math.floor(y0); const w = Math.ceil(x1) - x0 + 1, h = Math.ceil(y1) - y0 + 1, m = [];
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) m.push(f(x + x0 + 0.5, y + y0 + 0.5));
    const I = (x, y) => x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] >= (this.deep ? -0.9 : 0);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      if (!I(x, y)) continue; let v = m[y * w + x];
      if (edge && (!I(x - 1, y) || !I(x + 1, y) || !I(x, y - 1) || !I(x, y + 1))) { this.set(x + x0, y + y0, OUT); continue; }
      if (edge && !I(x, y - 2)) v += 0.14; if (edge && !I(x + 2, y)) v -= 0.16;
      v = v * 5.2 + ((x + y) & 1 ? 0.16 : -0.16); this.set(x + x0, y + y0, r[cl(Math.round(v), 0, 5)]);
    }
  }
  blit(s, sx, sy, w, h, x, y, f) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const k = ((sy + j) * s.w + sx + i) * 4; if (s.px[k + 3] < 128) continue; const c = [s.px[k], s.px[k + 1], s.px[k + 2]]; const q = f ? f(x + i, y + j, c) : c; if (q) this.set(x + i, y + j, q); } }
}
const ell = (cx, cy, rx, ry, ly = 0.35) => (x, y) => { const u = (x - cx) / rx, v = (y - cy) / ry, d = u * u + v * v; return d > 1 ? -1 : 0.62 - u * 0.3 - v * ly - d * 0.12; };
const line = (c, x0, y0, x1, y1, r, w = 3) => { const L = Math.hypot(x1 - x0, y1 - y0); c.shape(Math.min(x0, x1) - w, Math.min(y0, y1) - w, Math.max(x0, x1) + w, Math.max(y0, y1) + w, r, (x, y) => { const t = ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / L / L; if (t < 0 || t > 1) return -1; const d = ((x - x0) * (y1 - y0) - (y - y0) * (x1 - x0)) / L; return Math.abs(d) > w / 2 + 0.3 ? -1 : 0.55 + d / w * 0.5; }); };
module.exports = { path, png, cl, mix, hx, ramp, OUT, CLOAK, HOOD, LEA, SACK, WOOL, IRON, CLOTH, GOLD, SKIN, h2, Cv, ell, line };
