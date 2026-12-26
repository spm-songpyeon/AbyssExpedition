// 어비스 원정의 탐험가 시체: 막마다 한 명 (거미줄 · 녹슨 갑옷 · 그을림 · 모래 · 눈) × [안 뒤진 것, 뒤진 것]. node tools/sprite/mk_corpse.js
// 배낭에 기대앉은 채 굳은 모습. 피는 그리지 않고 해골로만 보여 줘요. 1점 = 1px, 발밑 자리는 칸의 (56, 70)
const { path, png, mix, cl, ramp, OUT, LEA, SACK, WOOL, IRON, GOLD, h2, Cv, ell, line } = require('./px_draw.js');
const W = 118, H = 80, OUTF = path.join(__dirname, '../../art/obj/corpse.png');
const BONE = ramp('3a3026', '6b5a45', '988467', 'c0ab88', 'ddcba8', 'f3e8cc'), HOLE = ramp('0c0808', '120c0c', '1a1212', '241818', '2e2020', '3a2a28');
const A = {
  cave: { coat: ramp('141b17', '1f2c24', '2d4033', '3f5743', '567257', '739072'), leg: ramp('1c1714', '2e2520', '43362d', '5a493c', '73604e', '8f7a63'), roll: ramp('2a2a20', '444433', '626148', '82805f', 'a19e78', 'bfbb94'), pack: LEA, bone: BONE },
  castle: { coat: ramp('161c33', '222c50', '324072', '465892', '6276ae', '8698c8'), leg: IRON, roll: WOOL, pack: LEA, bone: BONE },
  hell: { coat: ramp('120d0d', '1e1514', '2c1e1b', '3d2a24', '523830', '6b4a3e'), leg: ramp('100c0c', '1a1312', '261b19', '342522', '45312c', '59403a'), roll: ramp('1c1210', '30201a', '482f25', '604032', '7a5342', '946854'), pack: ramp('160f0c', '261914', '39261d', '4f3527', '684733', '835c43'), bone: ramp('241a16', '40302a', '61493c', '836650', 'a58567', 'c4a582') },
  desert: { coat: ramp('3c2a1c', '5c412a', '80603c', 'a27f52', 'c19f6d', 'dcc08e'), leg: ramp('33241a', '4c3727', '694e37', '86674a', 'a38161', 'bf9d7a'), roll: WOOL, pack: LEA, bone: ramp('4a3c2a', '7a6547', 'a68d67', 'cdb588', 'e8d5ac', 'fbf0d2') },
  ice: { coat: ramp('17232f', '233648', '335065', '476c84', '638ca4', '88b0c4'), leg: ramp('1b222b', '2b3541', '3f4c5b', '566677', '708294', '8fa1b1'), roll: ramp('2b1f33', '432f4e', '5f456b', '7c5d89', '9a7aa6', 'b89bc2'), pack: ramp('231d1e', '38302f', '504543', '6a5d59', '867873', 'a3958f'), bone: ramp('2f3a45', '556674', '7f929f', 'a8bac4', 'ccdbe1', 'eef7fa') },
};
const SILK = ramp('6e6e74', '8f8f95', 'aeaeb2', 'c9c9cc', 'e0e0e2', 'f6f6f7'), SAND = ramp('6a4526', '8c5f34', 'ad7c46', 'c9985b', 'dfb476', 'efcd95'), SNOW = ramp('6f8ea8', '93b0c6', 'b4cddd', 'd0e3ee', 'e6f2f8', 'ffffff');
const cap = (c, x0, y0, x1, y1, r, w, sh = 0) => { const L = Math.hypot(x1 - x0, y1 - y0) || 1; c.shape(Math.min(x0, x1) - w, Math.min(y0, y1) - w, Math.max(x0, x1) + w, Math.max(y0, y1) + w, r, (x, y) => { const t = cl(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / L / L, 0, 1), px = x - x0 - (x1 - x0) * t, py = y - y0 - (y1 - y0) * t, q = w * (1 - 0.12 * t), d = Math.hypot(px, py); return d > q ? -1 : cl(0.55 - (px * 0.35 + py * 0.75) / q * 0.42 - sh, 0, 1); }); };
const thin = (c, x0, y0, x1, y1, col, skip = 0) => { const n = Math.ceil(Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0))); for (let i = 0; i <= n; i++) if (!skip || h2(i, x0 + y1) > skip) c.set(Math.round(x0 + (x1 - x0) * i / n), Math.round(y0 + (y1 - y0) * i / n), Array.isArray(col[0]) ? col[2 + (h2(i, x0) * 3 | 0)] : col); };

function pack(c, p, open) {   // 배낭과 담요. 뒤진 뒤에는 뚜껑이 젖혀지고 속이 비어요
  const S = c.shape.bind(c), bx = 30, by = 44;
  if (!open) { S(8, 12, 54, 26, p.roll, (x, y) => { const u = (x - 30) / 21, v = (y - 19) / 6.2; return Math.abs(u) > 1 || Math.abs(v) > Math.sqrt(1 - Math.max(0, Math.abs(u) - 0.8) * 4.9) ? -1 : 0.62 - v * 0.42 - (Math.abs(u + 0.5) < 0.08 || Math.abs(u - 0.45) < 0.08 ? 0.42 : 0); }); }
  S(8, 20, 54, 72, p.pack, (x, y) => { const u = (x - bx) / 20, v = (y - by) / 25; return Math.pow(Math.abs(u), 2.6) + Math.pow(Math.abs(v), 3.2) > 1 ? -1 : 0.58 - u * 0.28 - v * 0.24; });
  if (open) {
    S(13, 18, 48, 34, HOLE, ell(30, 27, 15.5, 6)); S(6, 24, 20, 48, p.pack, (x, y) => { const v = (y - 25) / 21, u = (x - 13 + v * 3) / (6.5 - v * 1.5); return v < 0 || v > 1 || Math.abs(u) > 1 ? -1 : 0.72 - u * 0.25 - v * 0.3; });
    line(c, 24, 30, 27, 17, p.roll, 6);
  } else {
    S(10, 24, 51, 46, p.pack, (x, y) => { const u = (x - bx) / 19, v = (y - 25) / 19; return v < 0 || Math.abs(u) > 1 || v > 1 - Math.pow(Math.abs(u), 3) * 0.45 ? -1 : 0.74 - u * 0.26 - v * 0.26; });
    for (const x of [22, 38]) { line(c, x, 26, x, 52, p.pack, 3); S(x - 3, 44, x + 3, 50, GOLD, (X, Y) => Math.abs(X - x) < 2.6 && Math.abs(Y - 47) < 2.6 ? 0.6 : -1); }
  }
  S(14, 50, 32, 66, p.pack, (x, y) => { const u = (x - 23) / 8, v = (y - 58) / 6.8; return Math.max(Math.abs(u), Math.abs(v)) > 1 ? -1 : 0.6 - u * 0.2 - v * 0.24 - (Math.abs(v + 0.25) < 0.14 ? 0.3 : 0); });
}
function spill(c, p) {   // 뒤진 뒤 바닥에 쏟아진 것: 빈 병, 구겨진 지도, 천
  const S = c.shape.bind(c);
  S(0, 60, 20, 72, p.roll, (x, y) => { const u = (x - 9) / 9, v = (y - 67) / 4.6; return u * u + v * v > 1 ? -1 : 0.6 - u * 0.2 - v * 0.35 + Math.sin(x * 1.1) * 0.12; });
  S(18, 66, 34, 75, SACK, (x, y) => { const v = (y - 70.5) / 3.4, u = (x - 26 - v * 2) / 7; return Math.abs(u) > 1 || Math.abs(v) > 1 ? -1 : 0.8 - v * 0.1 - (Math.floor(x * 0.7 + y) % 4 == 0 ? 0.25 : 0); });
}
function body(c, k, p) {
  const S = c.shape.bind(c), iron = k == 'castle';
  // 뒤쪽 다리 → 몸 → 앞쪽 다리 → 팔 → 머리
  cap(c, 60, 56, 80, 50, p.leg, 5.5, 0.12); cap(c, 80, 50, 95, 60, p.leg, 4.8, 0.12); S(90, 52, 106, 68, LEA, (x, y) => { const u = (x - 97) / 7, v = (y - 60) / 6; return Math.pow(Math.abs(u), 2.4) + Math.pow(Math.abs(v), 2.4) > 1 ? -1 : 0.42 - u * 0.2 - v * 0.3; });
  S(36, 26, 76, 72, p.coat, (x, y) => { const t = (y - 28) / 40, cx = 52 + t * 5, w = 10 + Math.pow(cl(t, 0, 1), 0.7) * 9.5; const u = (x - cx) / w, ed = 1 + Math.sin(x * 1.3) * 0.035; if (t < 0 || t > ed || Math.abs(u) > 1 || (t < 0.18 && Math.abs(u) > 0.62 + t * 2.1)) return -1; return cl(0.56 - u * 0.26 - t * 0.14 + Math.sin(u * 7 + t * 4) * 0.13 * cl(t * 2, 0, 1), 0, 1); });
  if (iron) { S(42, 30, 66, 50, IRON, (x, y) => { const u = (x - 54) / 11, v = (y - 39) / 9.5; return Math.pow(Math.abs(u), 2.6) + Math.pow(Math.abs(v), 2.6) > 1 ? -1 : 0.62 - u * 0.36 - v * 0.24 - (Math.abs(u) < 0.07 ? 0.2 : 0) - (h2(x | 0, y | 0) > 0.93 ? 0.3 : 0); }); line(c, 45, 51, 67, 53, LEA, 4); }
  else { line(c, 44, 52, 70, 55, LEA, 4); S(55, 51, 61, 58, GOLD, (x, y) => Math.abs(x - 58) < 2.4 && Math.abs(y - 54.5) < 2.4 ? 0.62 : -1); line(c, 45, 32, 63, 52, LEA, 3); }
  cap(c, 58, 62, 80, 60, p.leg, 6); cap(c, 80, 60, 93, 70, p.leg, 5.2); S(88, 62, 106, 79, LEA, (x, y) => { const u = (x - 96.5) / 7.6, v = (y - 71) / 6.4; return Math.pow(Math.abs(u), 2.4) + Math.pow(Math.abs(v), 2.4) > 1 ? -1 : 0.6 - u * 0.24 - v * 0.34 - (v > 0.55 ? 0.2 : 0); });
  if (iron) S(74, 53, 87, 66, IRON, ell(80.5, 59, 6, 6));
  // 힘없이 떨어진 팔: 하나는 바닥에, 하나는 무릎에
  cap(c, 43, 35, 38, 50, p.coat, 5, 0.05); cap(c, 38, 50, 42, 62, p.coat, 4.4, 0.05); hand(c, 43, 66, p, -1);
  cap(c, 65, 36, 71, 47, p.coat, 5); cap(c, 71, 47, 68, 56, p.coat, 4.2); hand(c, 69, 59, p, 1);
  if (iron) { S(35, 28, 51, 41, IRON, ell(43, 34.5, 7, 6)); S(58, 29, 74, 42, IRON, ell(66, 35.5, 7, 6)); }
  head(c, k, p);
}
function hand(c, x, y, p, s) { c.shape(x - 4, y - 3, x + 4, y + 3, p.bone, ell(x, y, 3.6, 2.8)); for (let i = -1; i < 2; i++) { const d = p.bone[3 + (i & 1)]; for (let j = 0; j < 4; j++) { c.set(x + i * 2.4 + s * j * 0.5, y + 2 + j, j == 3 ? p.bone[1] : d); } } }
function head(c, k, p) {   // 고개를 떨군 해골
  const S = c.shape.bind(c), hx = 63, hy = 27;
  if (k == 'castle') {   // 면갑이 들린 투구
    S(hx - 14, hy - 15, hx + 13, hy + 13, IRON, (x, y) => { const u = (x - hx + 1) / 12.5, v = (y - hy) / 13; return Math.pow(Math.abs(u), 2.3) + Math.pow(Math.abs(v), 2.3) > 1 ? -1 : 0.66 - u * 0.32 - v * 0.24 - (h2(x | 0, (y | 0) + 7) > 0.94 ? 0.3 : 0); });
    line(c, hx - 5, hy - 13, hx - 17, hy - 4, WOOL, 6); S(hx - 21, hy - 7, hx - 12, hy + 7, WOOL, ell(hx - 17, hy, 4, 6));
  } else if (k == 'desert') {   // 두건과 터번
    S(hx - 16, hy - 15, hx + 13, hy + 18, p.coat, (x, y) => { const u = (x - hx + 1.5) / 13.5, v = (y - hy - 1) / 15; return Math.pow(Math.abs(u), 2.1) + Math.pow(Math.abs(v), 2.3) > 1 ? -1 : 0.66 - u * 0.3 - v * 0.26 + Math.sin(y * 0.9 + x * 0.35) * 0.1; });
    S(hx - 14, hy - 9, hx + 12, hy - 2, WOOL, (x, y) => { const u = (x - hx + 1) / 12.5, v = (y - hy + 5.5 + u * 1.5) / 2.8; return Math.abs(u) > 1 || Math.abs(v) > 1 ? -1 : 0.6 - v * 0.25 - u * 0.25; });
  } else {
    S(hx - 17, hy - 16, hx + 13, hy + 17, p.coat, (x, y) => { const v = (y - hy + 15) / 31; if (v < 0 || v > 1) return -1; const w = 13.5 * Math.pow(Math.sin(cl(v * 0.78 + 0.07, 0, 1) * Math.PI), 0.6), u = (x - hx + 1 + (1 - v) * 3) / w; return Math.abs(u) > 1 ? -1 : 0.68 - u * 0.3 - v * 0.26 + Math.sin(u * 5 + v * 6) * 0.06; });
    if (k == 'ice') S(hx - 13, hy - 9, hx + 13, hy + 14, SNOW, (x, y) => { const d = Math.hypot((x - hx - 1) / 11.5, (y - hy - 2) / 12); return d > 1 || d < 0.72 ? -1 : 0.5 + h2(x | 0, y | 0) * 0.4 - (y - hy) * 0.012; });
  }
  S(hx - 9, hy - 8, hx + 11, hy + 13, HOLE, ell(hx + 1, hy + 2, 9, 10));
  // 해골: 아래를 보며 살짝 오른쪽으로 기운 얼굴
  S(hx - 7, hy - 6, hx + 10, hy + 8, p.bone, (x, y) => { const u = (x - hx - 1.6) / 7.6, v = (y - hy - 0.4) / 6.6; return u * u + v * v > 1 ? -1 : 0.78 - u * 0.2 - v * 0.16; });
  S(hx - 5, hy + 5, hx + 7, hy + 14, p.bone, (x, y) => { const u = (x - hx - 0.8) / 4.8, v = (y - hy - 9 - u * 1.2) / 3.4; return Math.abs(u) > 1 || Math.abs(v) > 1 ? -1 : 0.58 - u * 0.2; });
  for (const [ex, w, dy] of [[hx - 1.6, 2.2, 1.9], [hx + 5.4, 2, 4]]) S(ex - 3, hy - 1, ex + 3, hy + 7, HOLE, (x, y) => Math.hypot((x - ex) / w, (y - hy - dy) / 2.5) > 1 ? -1 : 0.1, 0);
  c.set(hx + 1, hy + 6, OUT); c.set(hx + 1, hy + 5, OUT); for (let i = 0; i < 4; i++) { const y = hy + 8 + (i > 1 ? 1 : 0); c.set(hx - 2 + i * 2, y, OUT); c.set(hx - 2 + i * 2, y + 1, OUT); }
}
const sword = (c, x0, y0, x1, y1, r) => { const L = Math.hypot(x1 - x0, y1 - y0), ux = (x1 - x0) / L, uy = (y1 - y0) / L; line(c, x0, y0, x1, y1, r, 5); line(c, x0 - uy * 6, y0 + ux * 6, x0 + uy * 6, y0 - ux * 6, GOLD, 4); line(c, x0, y0, x0 - ux * 9, y0 - uy * 9, LEA, 4); };
function tops(c, f) {   // 위를 보는 면에 쌓기 (눈·모래·재)
  const src = Buffer.from(c.px), a = (x, y) => y < 0 ? 0 : src[(y * W + x) * 4 + 3];
  for (let x = 1; x < W - 1; x++) for (let y = 1; y < H; y++) if (a(x, y) && !a(x, y - 1)) f(x, y);
}
function one(k, open) {
  const c = new Cv(W, H), p = A[k];
  if (k == 'castle') c.shape(72, 22, 98, 54, p.coat, (x, y) => { const u = (x - 85) / 11.5, v = (y - 38) / 14.5; return v < -1 || v > 1 || Math.abs(u) > (v < 0.1 ? 1 : 1 - Math.pow((v - 0.1) / 0.9, 1.7)) ? -1 : (Math.abs(u) < 0.13 || Math.abs(v + 0.25) < 0.1 ? 0.95 : 0.5) - u * 0.24 - v * 0.1; });   // 뒤에 기대 놓은 방패
  if (k == 'ice') { line(c, 84, 6, 90, 62, LEA, 5); c.shape(74, 1, 98, 15, IRON, (x, y) => { const u = (x - 85) / 11, v = (y - 8 - u * u * 4) / 3; return Math.abs(u) > 1 || Math.abs(v) > 1 - Math.abs(u) * 0.7 ? -1 : 0.6 - v * 0.3 - u * 0.15; }); }   // 꽂아 둔 얼음 곡괭이
  pack(c, p, open); body(c, k, p);
  if (open) spill(c, p);
  if (k == 'cave') {   // 다리와 어깨에 감긴 거미줄
    for (const [x, y, w, h] of [[82, 60, 9, 8.5], [70, 60, 6, 8], [47, 42, 7, 9]]) c.shape(x - w, y - h, x + w, y + h, SILK, (X, Y) => { const u = (X - x) / w, v = (Y - y) / h, q = Math.sin(Y * 1.15 + X * 0.7) + Math.sin(Y * 0.5 - X * 1.1) * 0.7; return u * u + v * v > 1 || q < -0.1 ? -1 : 0.42 + q * 0.2 - v * 0.15; }, 0);
    for (const [a, b, d, e, s] of [[1, 60, 24, 34, 0.1], [5, 74, 40, 50, 0.1], [2, 68, 16, 48, 0.2], [112, 60, 78, 50, 0.1], [113, 76, 86, 60, 0.1], [104, 79, 78, 64, 0.1], [24, 30, 52, 16, 0.15], [30, 40, 60, 12, 0.2], [66, 79, 70, 64, 0.1]]) thin(c, a, b, d, e, SILK, s);
  }
  if (k == 'castle') sword(c, 104, 40, 110, 76, IRON);
  if (k == 'hell') { sword(c, 76, 74, 110, 77, ramp('1a1414', '2a1e1c', '3a2824', '4d3630', '66483e', '7d5a4c'));
    tops(c, (x, y) => { if (h2(x, 3) > 0.35) for (let j = 0; j < 1 + h2(x, 9) * 2; j++) c.set(x, y + j, [92 - j * 14, 82 - j * 13, 80 - j * 12]); });   // 재
    for (let i = 0; i < 46; i++) { const x = 8 + h2(i, 1) * 98 | 0, y = 24 + h2(i, 2) * 48 | 0; if (!c.a(x, y) || !c.a(x + 1, y + 1)) continue; const d = c.px[(y * W + x) * 4]; if (d > 110) continue; const e = h2(i, 5); c.set(x, y, e > 0.6 ? [255, 190, 90] : [236, 104, 38]); if (e > 0.4) { c.set(x + 1, y, [196, 62, 24]); c.set(x, y + 1, [150, 40, 20]); } } }   // 꺼지지 않은 불씨
  if (k == 'desert') {   // 모래에 반쯤 묻힘
    c.shape(0, 50, W, H, SAND, (x, y) => { const top = Math.min(66 + Math.sin(x * 0.09) * 2.2 - 9 * Math.exp(-Math.pow((x - 84) / 15, 2)) - 6 * Math.exp(-Math.pow((x - 16) / 13, 2)), 90), ed = 78 - Math.pow(Math.abs(x - 58) / 58, 3) * 11 + Math.sin(x * 0.55) * 0.8 + h2(x >> 1, 7) * 1.4; return y < top || y > ed || Math.abs(x - 58) > 57 ? -1 : 0.66 - (y - top) / 30 + Math.sin(y * 1.25 + Math.sin(x * 0.12) * 2.4) * 0.1; }, 0);
    tops(c, (x, y) => { if (y < 60 && h2(x >> 1, 4) > 0.42) c.set(x, y, SAND[4]), c.set(x, y + 1, SAND[3]); });
  }
  if (k == 'ice') {
    tops(c, (x, y) => { const n = y > 70 ? 1 : 2 + (h2(x >> 1, y >> 4) * 3.2 | 0); for (let j = -1; j < n; j++) c.set(x, y + j, j < 0 ? SNOW[5] : j == n - 1 ? SNOW[1] : SNOW[4]); });
    c.shape(0, 58, W, H, SNOW, (x, y) => { const top = 71 + Math.sin(x * 0.13 + 1) * 1.6 - 8 * Math.exp(-Math.pow((x - 6) / 12, 2)) - 7 * Math.exp(-Math.pow((x - 106) / 10, 2)), ed = 78 - Math.pow(Math.abs(x - 58) / 58, 3) * 10 + Math.sin(x * 0.55) * 0.8 + h2(x >> 1, 7) * 1.4; return y < top || y > ed || Math.abs(x - 58) > 57 ? -1 : 0.86 - (y - top) / 22; }, 0);
    for (const [x, y, n] of [[17, 47, 6], [40, 30, 5], [52, 30, 4], [73, 43, 6], [88, 13, 4], [95, 13, 5]]) for (let j = 0; j < n; j++) { c.set(x, y + j, SNOW[4]); if (j < n / 2) c.set(x + 1, y + j, SNOW[2]); }
  }
  return c;
}
const ks = ['cave', 'castle', 'hell', 'desert', 'ice'], m = new Cv(W * 2, H * 5);
ks.forEach((k, j) => [0, 1].forEach(o => m.blit(one(k, o == 1), 0, 0, W, H, o * W, j * H)));
png.write(OUTF, m); console.log('시체', m.w, m.h);
