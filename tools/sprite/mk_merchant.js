// 필드 상점의 수상한 상인: 후드 쓴 상인 (숨 쉬는 그림 8장 + 눈 깜빡 1장) + 짐 실은 수레. node tools/sprite/mk_merchant.js
// 수레·상자·등불은 마을 그림(art/town/gen)을 그대로 쓰고, 상인과 짐은 코드로 그려요. 1점 = 1px
const { path, png, mix, cl, ramp, OUT, CLOAK, HOOD, LEA, SACK, WOOL, IRON, CLOTH, GOLD, SKIN, h2, Cv, ell, line } = require('./px_draw.js'), T = path.join(__dirname, '../../art/town/');
// 등불: 어디든 달 수 있게 따로
function lantern(c, x, y, g) {   // x, y = 고리 위
  const o = (i, j, q) => c.set(x + i, y + j, q);
  for (const [i, j] of [[0, 0], [-1, 1], [1, 1], [0, 2]]) o(i, j, IRON[2]);
  for (let j = 3; j < 7; j++) for (let i = -(j - 2); i <= j - 2; i++) o(i, j, Math.abs(i) == j - 2 || j == 3 ? OUT : IRON[i < 0 ? 4 : 2]);
  for (let j = 7; j < 16; j++) for (let i = -5; i <= 5; i++) {
    const s = Math.abs(i) == 5, b = j == 15; if (s || b) { o(i, j, b ? OUT : i < 0 ? IRON[2] : OUT); continue; }
    if (j == 7 || j == 14) { o(i, j, IRON[j == 7 ? 3 : 1]); continue; } if (i == 0 && j < 9) { o(i, j, IRON[1]); continue; }
    const d = Math.hypot(i, (j - 11.5) * 0.8) - g * 1.2; o(i, j, d < 1 ? GOLD[5] : d < 2.4 ? GOLD[4] : d < 3.6 ? GOLD[3] : GOLD[2]);
  }
}
function merchant(c, X, k) {   // X = 칸 왼쪽, k = 몇 번째 장 (0~8)
  const br = Math.sin(k % 8 / 8 * Math.PI * 2), by = Math.round(br * 1.0), sw = Math.sin(k % 8 / 8 * Math.PI * 2 + 0.9) * 1.4;   // 숨쉬기 · 등불 흔들림
  const cx = X + 50, S = c.shape.bind(c);
  // 등짐: 두툼한 가죽 배낭 + 둘둘 만 담요 + 매달린 냄비와 두루마리
  S(cx - 27, 14 + by, cx + 27, 72 + by, LEA, ell(cx + 2, 44 + by, 25, 28));
  line(c, cx + 14, 6 + by, cx + 24, 34 + by, SACK, 6); line(c, cx + 20, 8 + by, cx + 27, 32 + by, WOOL, 5);   // 두루마리와 천
  S(cx - 26, 9 + by, cx + 24, 25 + by, WOOL, (x, y) => { const u = (x - cx + 1) / 24, v = (y - 17 - by) / 7.5; return Math.abs(u) > 1 || Math.abs(v) > Math.sqrt(1 - Math.max(0, Math.abs(u) - 0.8) * 4.9) ? -1 : 0.62 - v * 0.42 - (Math.abs(u + 0.45) < 0.07 || Math.abs(u - 0.5) < 0.07 ? 0.4 : 0) + (Math.floor((x - cx) / 4) & 1 ? 0.06 : 0); });
  S(cx + 19, 46 + by, cx + 35, 62 + by, IRON, ell(cx + 27 + sw * 0.5, 54 + by, 7, 7.5)); S(cx + 23, 50 + by, cx + 32, 59 + by, IRON, (x, y) => Math.hypot(x - cx - 27 - sw * 0.5, y - 54 - by) < 4 ? 0.1 : -1, 0);
  // 망토: 종 모양. 주름은 아래로 갈수록 벌어져요
  const hem = 101, top = 40 + by, half = y => { const t = cl((y - top) / (hem - top), 0, 1); return 15 + 15 * Math.pow(t, 0.75) + (t < 0.15 ? -7 * (1 - t / 0.15) : 0); };
  S(cx - 34, top, cx + 34, hem + 3, CLOAK, (x, y) => {
    const t = (y - top) / (hem - top), w = half(y), u = (x - cx) / w, ed = hem - 2 + Math.sin(u * 9 + 1) * 1.8 - u * u * 3; if (Math.abs(u) > 1 || y > ed) return -1;
    const fo = Math.sin(u * 11 + Math.sin(t * 3) * 0.7 + (sw * 0.12) * t); let v = 0.5 - u * 0.26 - t * 0.12 + fo * 0.17 * cl(t * 1.6, 0.15, 1);
    if (y > ed - 5) v -= 0.1; if (Math.abs(u - 0.06) < 0.035 + 0.02 * t && t > 0.2) v = 0.02;       // 앞섶
    return cl(v, 0, 1);
  });
  // 앞섶 사이 허리띠와 주머니들
  S(cx - 20, 71 + by, cx + 22, 77 + by, LEA, (x, y) => Math.abs(x - cx) > half(y) * 0.86 || y < 72 + by + Math.abs(x - cx) * 0.03 || y > 76 + by ? -1 : 0.55 - (x - cx) / 60);
  S(cx + 5, 74 + by, cx + 17, 87 + by, LEA, ell(cx + 11, 80.5 + by, 5.5, 6)); S(cx + 8, 78 + by, cx + 14, 81 + by, GOLD, (x, y) => Math.abs(x - cx - 11) < 1.6 && Math.abs(y - 79.5 - by) < 1.6 ? 0.75 : -1, 0);
  for (const [dx, r] of [[-15, ramp('241038', '3f1a5c', '6a2c94', '9b4cc8', 'c884ec', 'f0ccff')], [-9, ramp('08281c', '0f4a30', '1a7a4a', '34ac66', '70d890', 'ccffd8')]]) {   // 물약병 둘
    S(cx + dx - 3, 77 + by, cx + dx + 3, 86 + by, r, (x, y) => Math.hypot(x - cx - dx, (y - 82 - by) * 0.95) < 3.6 ? 0.7 - (x - cx - dx) * 0.13 : Math.abs(x - cx - dx) < 1.6 && y < 80 + by ? 0.85 : -1); }
  // 어깨 덮개 + 후드
  S(cx - 21, 36 + by, cx + 21, 56 + by, HOOD, (x, y) => { const u = (x - cx) / 20, v = (y - 37 - by) / 17; const e = 1 - Math.pow(Math.abs(u), 2.4) * 0.75 + Math.sin(u * 14) * 0.05; return Math.abs(u) > 1 || v < 0 || v > e ? -1 : 0.62 - u * 0.24 - v * 0.34 + Math.sin(u * 8) * 0.07; });
  S(cx - 17, 12 + by, cx + 17, 50 + by, HOOD, (x, y) => {   // 뾰족하게 앞으로 숙인 후드
    const v = (y - 13 - by) / 34; if (v < 0 || v > 1) return -1; const w = 15.5 * Math.pow(Math.sin(cl(v * 0.8 + 0.06, 0, 1) * Math.PI), 0.62), ox = cx - 1 - (1 - v) * 3; const u = (x - ox) / w;
    return Math.abs(u) > 1 ? -1 : 0.68 - u * 0.28 - v * 0.3 + Math.sin(u * 5 + v * 6) * 0.05; });
  S(cx - 12, 25 + by, cx + 9, 46 + by, ramp('050407', '08060b', '0c0910', '120d17', '191320', '221a2a'), (x, y) => { const u = (x - cx + 2) / 10, v = (y - 35.5 - by) / 10.5; return Math.pow(Math.abs(u), 2.1) + Math.pow(Math.abs(v), 2.1) * (v < 0 ? 1.15 : 1) > 1 ? -1 : 0.25 + v * 0.35; });
  // 입을 가린 붉은 목도리
  S(cx - 13, 41 + by, cx + 11, 51 + by, WOOL, (x, y) => { const u = (x - cx + 1.5) / 11, v = (y - 45.5 - by - u * u * 1.5 + 1) / 4.2; return Math.abs(u) > 1 || Math.abs(v) > Math.sqrt(1 - u * u * 0.8) ? -1 : 0.56 - v * 0.3 - u * 0.2 + Math.sin(x * 0.9 + y * 0.6) * 0.08; });
  // 눈: 후드 속에서 노랗게 빛나요. 가끔 깜빡
  const ey = 36 + by; if (k != 8) for (const ex of [cx - 7, cx + 1]) { c.set(ex, ey, GOLD[5]); c.set(ex + 1, ey, GOLD[5]); c.set(ex + 2, ey, GOLD[3]); c.set(ex, ey + 1, GOLD[3]); c.set(ex + 1, ey + 1, GOLD[4]); c.set(ex - 1, ey, GOLD[1]); c.set(ex + 1, ey - 1, GOLD[1]); }
  else for (const ex of [cx - 7, cx + 1]) for (let i = 0; i < 3; i++) c.set(ex + i, ey + 1, GOLD[1]);
  // 등불 든 팔 (왼쪽 앞) · 반대 손은 앞섶에
  const hx0 = cx - 31, hy = 56 + by;
  S(cx - 34, 46 + by, cx - 8, 68 + by, CLOAK, (x, y) => { const t = (cx - 11 - x) / 18; if (t < 0 || t > 1) return -1; const m = 52 + by + t * 4, w = 5 + t * 3.2; const v = (y - m - t * 2) / w; return Math.abs(v) > 1 ? -1 : 0.6 - v * 0.32 + Math.sin(t * 9) * 0.07; });
  S(hx0 - 4, hy - 4, hx0 + 5, hy + 5, LEA, ell(hx0 + 0.5, hy + 0.5, 4.2, 4)); lantern(c, Math.round(hx0 + sw * 0.7), hy + 4, 0.4 + 0.6 * h2(k, 3));
}
// ---- 상인 9장
const FW = 92, FH = 106, N = 9, m = new Cv(FW * N, FH); for (let k = 0; k < N; k++) merchant(m, k * FW, k); png.write(T + 'merchant.png', m);
// ---- 수레: 상자, 자루, 양탄자, 칼과 도끼, 등불 달린 장대
const cart = png.read(T + 'gen/cart.png'), box = png.read(T + 'gen/crates.png'), lamp = png.read(T + 'gen/lamp.png'), OY = 80, c = new Cv(172, cart.h + OY);
c.blit(cart, 0, 0, cart.w, cart.h, 0, OY); const base = Buffer.from(c.px);
const pole = (x0, y0, x1, y1, r, w) => line(c, x0, y0 + OY, x1, y1 + OY, r, w);
pole(152, -78, 152, 40, LEA, 5); pole(104, -70, 158, -73, LEA, 5); pole(136, -70, 151, -52, LEA, 3);      // 장대
pole(66, -34, 72, 40, IRON, 5); pole(55, -33, 77, -36, GOLD, 4); pole(65, -44, 66, -34, LEA, 4); c.shape(61, OY - 50, 69, OY - 42, GOLD, ell(65, OY - 46, 3.2, 3.2));   // 거꾸로 꽂힌 칼
c.blit(box, 35, 0, 72, 75, 80, OY - 28, (x, y, q) => mix(q, [30, 16, 24], 0.1));
function roll(x0, y0, x1, y1, r, w, bands) {   // 둘둘 만 양탄자: 몸통 + 소용돌이 끝
  const L = Math.hypot(x1 - x0, y1 - y0); x0 += 0; y0 += OY; y1 += OY;
  c.shape(Math.min(x0, x1) - w, Math.min(y0, y1) - w, Math.max(x0, x1) + w, Math.max(y0, y1) + w, r, (x, y) => { const t = ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / L / L, d = ((x - x0) * (y1 - y0) - (y - y0) * (x1 - x0)) / L; if (t < 0 || t > 1 || Math.abs(d) > w) return -1; const q = t * L % 13; return 0.56 + d / w * 0.32 + (q < 3 && bands ? 0.24 : q < 4.2 && bands ? -0.24 : 0); });
  c.shape(x0 - w - 1, y0 - w, x0 + w + 1, y0 + w, r, (x, y) => { const X = x - x0, Y = (y - y0) * 1.35, d = Math.hypot(X, Y); return d > w + 0.6 ? -1 : 0.6 + Math.sin(d * 1.9 + Math.atan2(Y, X)) * 0.28; });
}
roll(84, -6, 104, 62, CLOTH, 9, 1); roll(70, 2, 96, 70, WOOL, 9, 1);
function sack(cx, cy, rx, ry, r, tie) {   // 자루: 아래가 퍼진 모양, 묶은 목에서 주름이 퍼져요
  cy += OY; c.shape(cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1, r, (x, y) => { const v = (y - cy) / ry, w = rx * (v < 0 ? Math.sqrt(1 - Math.pow(-v, 2.2)) * 0.96 : Math.pow(1 - Math.pow(v, 4), 0.5)), u = (x - cx) / w; if (Math.abs(v) >= 1 || Math.abs(u) > 1) return -1; const an = Math.atan2(x - cx, y - (cy - ry - 4)); return 0.66 - u * 0.24 - v * 0.2 + Math.sin(an * 13) * 0.09 * (0.6 - v * 0.6); });
  const n = cy - ry; c.shape(cx - 8, n - 9, cx + 8, n + 3, r, (x, y) => { const v = (y - n + 2) / 6; return y < n - 7 + Math.sin(x * 1.4) * 1.3 || y > n + 2 || Math.abs(x - cx) > 2.8 + Math.abs(v) * 4 ? -1 : 0.6 - (x - cx) * 0.04 + Math.sin(x * 1.7) * 0.12; });
  c.shape(cx - 5, n - 3, cx + 5, n + 1, tie, (x, y) => Math.abs(x - cx) < 4.4 && Math.abs(y - n + 1) < 1.9 ? 0.6 : -1);
}
sack(56, 38, 17, 19, SACK, WOOL); sack(82, 58, 16, 17, LEA, GOLD); sack(108, 58, 13, 13, SACK, CLOTH);
// 앞쪽 널빤지는 짐 앞으로 다시 (앞 테두리 선 아래는 수레 그대로)
for (let y = 0; y < cart.h; y++) for (let x = 0; x < cart.w; x++) { const L = x < 38 ? 48 : x < 86 ? 50 + (x - 38) * 0.5 : x < 96 ? 74 : 73 - (x - 96) * 0.67; if (y < L) continue; const i = ((y + OY) * c.w + x) * 4; if (base[i + 3]) base.copy(c.px, i, i, i + 4); else if (c.px[i + 3]) c.px[i + 3] = 0; }
c.blit(lamp, 37, 46, 37, 52, 94, 14, (x, y, q) => (q[0] > 60 && q[2] > q[1] * 1.25 && q[0] > q[1] * 1.5) || (y < 18 && x > 118) ? null : q); for (const y of [9, 10, 11, 12, 13, 14]) c.set(112 + (y & 1), y, IRON[3]);     // 매달린 등불
png.write(T + 'merchant_cart.png', c); console.log('상인', m.w, m.h, '수레', c.w, c.h);
