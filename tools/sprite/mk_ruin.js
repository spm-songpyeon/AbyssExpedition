// 2막 무너진 벽 바탕 그림: 가로로 이어지는 벽돌 벽 (1점 = 화면 2px). 게임이 세로 줄마다 다른 높이로 잘라 써요. node tools/sprite/mk_ruin.js → art/field/castle/rwall.png
const path = require('path'), png = require('./png.js'), D = path.join(__dirname, '../../art/field/castle/');
const H = (x, y, s = 0) => { let h = (Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)) >>> 0; h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const R = ['#1d1a1f', '#352e33', '#50454a', '#6b5d5a', '#8a786c', '#ab9682'].map(hex);
const W = 144, HH = 40, b = Buffer.alloc(W * HH * 4);
for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) {
  const yb = HH - 1 - y, row = Math.floor(yb / 6), m = yb % 6, off = row % 2 * 6, col = Math.floor((x + off) / 12) % 12, u = (x + off) % 12;
  let t = 3 + (H(col, row, 1) < 0.28 ? -1 : 0) + (H(col, row, 2) > 0.86 ? 1 : 0);
  if (m === 0 || u === 0) t = 1; else if (m === 5) t += 1; else if (m === 1 || u === 11) t -= 1;
  if (H(x, y, 4) > 0.94) t -= 1;
  if (yb < 3) t = yb === 2 ? 4 : 2;                                  // 밑단 돌
  const wx = (x + 24) % 48 - 24;                                     // 48점마다 아치 창
  const top = 31 - Math.floor(wx * wx / 7), inside = Math.abs(wx) <= 5 && yb >= 13 && yb <= top;
  const rim = !inside && Math.abs(wx) <= 8 && yb >= 11 && yb <= top + 4 + (Math.abs(wx) > 5 ? 6 : 0) && yb <= 34;
  if (rim) t = (yb <= 12 || (Math.abs(wx) + yb) % 5 === 0) ? 2 : (wx < 0 ? 5 : 4);
  const i = (y * W + x) * 4, c = R[Math.max(0, Math.min(5, t))];
  b[i] = c[0]; b[i + 1] = c[1]; b[i + 2] = c[2]; b[i + 3] = inside ? 0 : 255;
  if (!inside && Math.abs(wx) === 6 && yb >= 13 && yb <= 31 && wx > 0) { b[i] = R[1][0]; b[i + 1] = R[1][1]; b[i + 2] = R[1][2]; }
}
png.write(D + 'rwall.png', { w: W, h: HH, px: b }); console.log('rwall', W, HH);
