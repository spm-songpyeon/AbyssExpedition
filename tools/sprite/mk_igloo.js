// 5막 얼음집 그림 (1점 = 화면 2px). node tools/sprite/mk_igloo.js → art/field/ice/igloo.png · igloo_b.png (반쯤 무너진 것)
const path = require('path'), png = require('./png.js'), D = path.join(__dirname, '../../art/field/ice/');
const H = (x, y, s = 0) => { let h = (Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263) + Math.imul(s | 0, 974634777)) >>> 0; h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), cl = (v, a, b) => Math.max(a, Math.min(b, v));
const ICE = ['#22365a', '#35547f', '#5480ab', '#86b1d0', '#bfdcea', '#eef9fd'].map(hex), DK = ['#0b1220', '#131f36', '#1d3050', '#2b466e'].map(hex);
function make(name, broken) {
  const W = 104, HH = 70, px = new Uint8Array(W * HH * 4), cx = 52, by = 46, R = 44, a = 0.34, b = 0.92;
  const set = (x, y, c, al = 255) => { if (x < 0 || y < 0 || x >= W || y >= HH) return; const i = (y * W + x) * 4; px[i] = c[0]; px[i + 1] = c[1]; px[i + 2] = c[2]; px[i + 3] = al; };
  // 화면 점 → 반구 위의 점 (앞쪽·안쪽)
  const hit = (x, y) => { const X = (x - cx) / R, s = (y - by) / R, c = 1 - X * X; if (c <= 0) return null; const A = a * a + b * b, B = 2 * b * s, C = s * s - a * a * c, d = B * B - 4 * A * C; if (d < 0) return null; const q = Math.sqrt(d); return [(-B + q) / 2 / A, (-B - q) / 2 / A].map(Z => ({ X, Z, Y: (b * Z + s) / a })); };
  const cell = p => { const lat = Math.asin(cl(p.Z, 0, 1)) / 1.5708, row = Math.min(5, Math.floor(lat * 5.6)), n = [16, 15, 12, 9, 6, 3][row]; return [row, Math.floor(((Math.atan2(p.X, p.Y) / 6.2832 + 1 + row * 0.5 / n) % 1) * n)]; };
  const gone = p => { if (!broken) return false; const [r, c] = cell(p), lon = Math.atan2(p.X, p.Y); return r >= (lon > 0.1 && lon < 2.4 ? 1 + (H(c, r, 3) < 0.45 ? 1 : 0) : lon > -0.7 && lon < 2.9 ? 3 : 4 + (H(c, r, 5) < 0.4 ? 1 : 0)); };
  for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) {
    const h = hit(x, y); if (!h) continue;
    const f = h[0]; if (f.Z < 0) continue;
    if (!gone(f)) {
      const [r, c] = cell(f), l = hit(x - 1, y), u = hit(x, y + 1), ne = (q) => { if (!q || q[0].Z < 0) return false; const k = cell(q[0]); return k[0] !== r || k[1] !== c; };
      let t = 0.5 + 0.55 * (-0.55 * f.X + 0.3 * f.Y + 0.62 * f.Z - 0.3) + (H(c, r, 1) - 0.5) * 0.16;
      let k = cl(Math.floor(t * 6), 0, 5); const seam = ne(l) || ne(u); if (seam) k = Math.max(0, k - 2); else if (ne(hit(x, y - 1)) || ne(hit(x + 1, y))) k = Math.min(5, k + (f.X < 0.2 ? 1 : 0));
      if (!broken && f.Z > 0.9 + 0.05 * Math.sin(x * 0.9) || f.Z < 0.07 + 0.04 * Math.sin(x * 0.7)) k = f.X > 0.5 ? 4 : 5;      // 쌓인 눈
      set(x, y, ICE[k]);
    } else {
      const g = h[1];
      if (g.Z >= 0 && gone(g)) continue;
      if (g.Z >= 0) { const [r, c] = cell(g), q = hit(x - 1, y), w = hit(x, y + 1), sm = [q, w].some(o => o && o[1].Z >= 0 && cell(o[1]).join() !== [r, c].join()); set(x, y, DK[sm ? 1 : g.X > 0.1 ? 3 : 2]); }
      else set(x, y, H(x >> 1, y, 2) > 0.8 ? ICE[2] : DK[3]);          // 안쪽 바닥에 쌓인 눈
    }
  }
  // 드나드는 굴: 앞으로 튀어나온 둥근 천장 + 앞면 아치
  const tx = broken ? 40 : 52, fy = 66, hw = 13, th = 19, arch = (x, y, w, h) => { const u = (x - tx) / w, v = (fy - y) / h; return v >= 0 && (v < 0.45 ? Math.abs(u) <= 1 : u * u + ((v - 0.45) / 0.55) ** 2 <= 1); };
  for (let k = 11; k >= 0; k--) for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) if (arch(x, y + k, hw, th)) set(x, y, ICE[cl((x < tx - 4 ? 4 : x < tx + 5 ? 3 : 1) - (k % 6 === 5 ? 1 : 0), 0, 5)]);
  for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) if (arch(x, y, hw, th)) {
    const inn = arch(x, y, hw - 4, th - 4), an = Math.atan2(fy - 8 - y, x - tx);
    if (!inn) set(x, y, ICE[cl((x < tx ? 5 : 4) - (Math.floor((an + 7) * 3.1) !== Math.floor((an + 7.12) * 3.1) ? 2 : 0), 0, 5)]);
    else { const d = (fy - y) / th; set(x, y, broken ? DK[d < 0.2 ? 2 : d < 0.5 ? 1 : 0] : d < 0.12 ? hex('#c8823c') : d < 0.26 ? hex('#7d4a2c') : d < 0.45 ? hex('#3a2630') : DK[0]); }
  }
  if (broken) for (let i = 0; i < 9; i++) { const x0 = 74 + H(i, 1, 8) * 24, y0 = 56 + H(i, 2, 8) * 9, s = 3 + H(i, 3, 8) * 4; for (let y = 0; y < s; y++) for (let x = 0; x < s * 1.5; x++) set(Math.round(x0 + x), Math.round(y0 + y - s), ICE[y < 1 ? 5 : x < 1 ? 4 : y > s - 2 ? 1 : 3]); }
  // 테두리와 발밑 그늘
  const s = px.slice(), A = (x, y) => x < 0 || y < 0 || x >= W || y >= HH ? 0 : s[(y * W + x) * 4 + 3];
  for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) if (!A(x, y)) { if (A(x - 1, y) || A(x + 1, y) || A(x, y - 1) || A(x, y + 1)) set(x, y, hex('#16233c')); else { const d = ((x - cx - 4) / 48) ** 2 + ((y - 52) / 16) ** 2; if (d < 1 && y > 44) set(x, y, [14, 24, 48], d < 0.75 ? 110 : 60); } }
  png.write(D + name + '.png', { w: W, h: HH, px: Buffer.from(px) }); console.log(name);
}
make('igloo', false); make('igloo_b', true);
