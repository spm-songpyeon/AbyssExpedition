// 미믹 (이빨 달린 보물상자): 8방향 × 서기·걷기 둘·물기. node tools/sprite/mk_mimic.js → art/enemies/mimic8.png + data/enemy_sprites.json
const fs = require('fs'), { path, cl, ramp, OUT, IRON, GOLD, png, Cv, ell, line } = require('./px_draw.js'), R = path.join(__dirname, '../../');
const WOOD = ramp('2c1712', '4a271a', '6e3c24', '935432', 'b87344', 'd8975c'), MEAT = ramp('1a060c', '34101a', '5a1a28', '862a38', 'b04450', 'd4707a'), TONG = ramp('4a1024', '7a1c38', 'aa3050', 'd04c68', 'ec7888', 'ffa8ac'), TOOTH = ramp('6a5a4c', 'a08c74', 'cdbb9c', 'ece0c4', 'fff8e4', 'ffffff'), CLAW = ramp('241612', '3e261c', '5c3a28', '7c5238', '9c6c4a', 'bc8a62');
const FW = 96, FH = 104, GY = 96;   // 한 칸 크기 · 발 높이
const c = new Cv(FW * 8, FH * 4); c.deep = true;
const tooth = (x, y, w, h, up) => c.shape(x - w, Math.min(y, y + (up ? -h : h)) - 1, x + w, Math.max(y, y + (up ? -h : h)) + 1, TOOTH, (X, Y) => { const t = up ? (y - Y) / h : (Y - y) / h; return t < 0 || t > 1 || Math.abs(X - x) > w * (1 - t * 0.85) ? -1 : 0.86 - (X - x) / w * 0.22 - t * 0.12; });
const EYE = ramp('b83a10', 'e87818', 'ffb428', 'ffe060', 'fff4a8', 'ffffff');
const eye = (x, y, r, lx) => { x = Math.round(x); y = Math.round(y); r = Math.round(r) + 0.4; for (let j = -6; j <= 6; j++) for (let i = -6; i <= 6; i++) { const d = Math.hypot(i, j); if (d <= r) c.set(x + i, y + j, d > r - 1 ? EYE[0] : EYE[cl(Math.round(3.4 - (i + j) * 0.35 - d * 0.3), 1, 4)]); } for (let j = -3; j <= 3; j++) { c.set(x + lx, y + j, OUT); if (Math.abs(j) < 2) c.set(x + lx + 1, y + j, OUT); } c.set(x - 2, y - 2, EYE[5]); };
const claw = (x, y, s) => { c.shape(x - 7, y - 9, x + 7, y + 1, CLAW, ell(x, y - 4, 6.5, 5)); for (const d of [-4, 0, 4]) c.shape(x + d - 2, y - 3, x + d + 2, y + 2, TOOTH, (X, Y) => Math.abs(X - x - d) > 1.6 - (Y - y + 3) * 0.25 || Y < y - 3 || Y > y + 1.5 ? -1 : 0.7); };
// 앞모습. o = 옆으로 돈 정도 (-1 왼쪽 아래 · 0 앞 · 1 오른쪽 아래), g = 입 벌린 크기, h = 뛰어오른 높이, st = 발 순서
function front(X, Y, o, g, h, st, tongue) {
  const cx = X + 48, b = Y + GY - h, w = 31, sk = o * 7, S = c.shape.bind(c);
  claw(cx - 25 + st * 2, Y + GY - Math.max(0, st) * 4 - h * 0.4); claw(cx + 25 + st * 2, Y + GY + Math.min(0, st) * 4 - h * 0.4);
  const top = b - 27, lid = top - g;     // 몸통 윗선 · 뚜껑 아랫선
  // 입 속
  S(cx - w + 2, lid - 5, cx + w - 2, top + 6, MEAT, (x, y) => Math.abs(x - cx) > w - 3 || y < lid - 4 || y > top + 5 ? -1 : 0.12 + cl((y - lid) / (g + 9), 0, 1) * 0.42 - Math.abs(x - cx) / w * 0.2);
  // 몸통: 널빤지 + 쇠띠 + 금테
  S(cx - w, top, cx + w, b - 3, WOOD, (x, y) => { const u = (x - cx) / w, v = (y - top) / 24; if (Math.abs(u) > 1 - Math.max(0, v - 0.8) * 0.25 || v < 0 || v > 1) return -1; return 0.62 - (u - o * 0.3) * 0.2 - v * 0.22 - ((y - top) % 8 < 1 ? 0.32 : 0) + (((x * 7 + y * 31) | 0) % 13 == 0 ? 0.1 : 0); });
  for (const d of [-20, 20]) S(cx + d - 4, top, cx + d + 4, b - 3, IRON, (x, y) => Math.abs(x - cx - d) > 3 || y < top || y > b - 4 ? -1 : 0.62 - (x - cx - d) * 0.09 - (y - top) * 0.008 + ((y - top | 0) % 9 == 4 && Math.abs(x - cx - d) < 1.2 ? 0.3 : 0));
  S(cx - w - 1, top - 2, cx + w + 1, top + 5, GOLD, (x, y) => Math.abs(x - cx) > w + 0.5 || y < top - 1 || y > top + 4 ? -1 : 0.72 - (x - cx) / w * 0.18 - (y - top) * 0.07);
  // 뚜껑: 둥근 윗면
  S(cx - w - 1, lid - 27, cx + w + 1, lid + 1, WOOD, (x, y) => { const u = (x - cx) / w, v = (lid - y) / 25; if (Math.abs(u) > 1 || v < 0 || v > 1 - Math.pow(Math.abs(u), 5) * 0.4) return -1; return 0.42 + v * 0.42 - (u - o * 0.3) * 0.2 - ((lid - y) % 8 < 1 ? 0.3 : 0) + (((x * 5 + y * 17) | 0) % 11 == 0 ? 0.08 : 0); });
  for (const d of [-20, 20]) S(cx + d - 4, lid - 26, cx + d + 4, lid, IRON, (x, y) => Math.abs(x - cx - d) > 3 || y < lid - 25 + (Math.abs(d) > 0 ? 1 : 0) || y > lid ? -1 : 0.5 + (lid - y) * 0.012 - (x - cx - d) * 0.09 + ((lid - y | 0) % 9 == 5 && Math.abs(x - cx - d) < 1.2 ? 0.3 : 0));
  S(cx - w - 1, lid - 5, cx + w + 1, lid + 1, GOLD, (x, y) => Math.abs(x - cx) > w + 0.5 || y < lid - 4 || y > lid + 0.5 ? -1 : 0.66 - (x - cx) / w * 0.18);
  // 자물쇠는 뚜껑에 매달려 있어요
  S(cx + sk - 5, lid - 8, cx + sk + 5, lid + 5, GOLD, (x, y) => Math.abs(x - cx - sk) > 4.4 || y < lid - 7 || y > lid + 4 ? -1 : 0.86 - (x - cx - sk) * 0.05 - (y - lid) * 0.02); for (let j = -3; j < 1; j++) c.set(cx + sk, lid + j, OUT); c.set(cx + sk - 1, lid - 3, OUT); c.set(cx + sk + 1, lid - 3, OUT);
  // 이빨: 위는 길고 아래는 어긋나게
  if (g > 4) { const th = Math.min(12, g * 0.75); for (const d of [-26, -16, -9, 9, 16, 26]) tooth(cx + d, lid + 1, 3.6, th * (Math.abs(d) == 16 ? 1.25 : 0.85), false); for (const d of [-23, -12, 0, 12, 23]) if (!(tongue && Math.abs(d - sk) < 9)) tooth(cx + d, top - 1, 3.4, th * 0.8, true); }
  else for (const d of [-24, -14, 14, 24]) tooth(cx + d, lid, 3, 8, false);
  // 눈: 입 속 어둠에서 노려봐요
  if (g > 12) { eye(cx - 12 + sk * 0.6, lid + g * 0.45, 4.6, Math.round(o * 1.6)); eye(cx + 12 + sk * 0.6, lid + g * 0.45, 4.6, Math.round(o * 1.6)); }
  if (tongue) {   // 혀: 입에서 흘러나와 앞으로 늘어져요
    const L = 30 + tongue * 13; S(cx - 26, top - 6, cx + 26, Y + FH, TONG, (x, y) => { const t = (y - top + 5) / L; if (t < 0 || t > 1) return -1; const m = cx + sk * (0.6 + t * 1.6) + Math.sin(t * 5.2) * 3.5, W = 7.5 - t * 2.4 - (t > 0.88 ? (t - 0.88) * 26 : 0); const d = (x - m) / W; return Math.abs(d) > 1 || y > Y + GY + 5 ? -1 : 0.74 - d * 0.22 - t * 0.12 - (Math.abs(d) < 0.12 ? 0.3 : 0); });
  }
}
// 옆모습 (오른쪽을 봐요). a = 뚜껑을 젖힌 각도
function side(X, Y, m, a, h, st, tongue) {
  const cx = X + 48, b = Y + GY - h, f = m ? -1 : 1, w = 24, top = b - 27, S = c.shape.bind(c), hx0 = -w, hy = top;   // 경첩 = 뒤쪽 위
  claw(cx - f * 15 + f * st * 3, Y + GY - Math.max(0, st) * 4 - h * 0.4); claw(cx + f * 16 + f * st * 3, Y + GY + Math.min(0, st) * 4 - h * 0.4);
  const ca = Math.cos(a), sa = Math.sin(a), L = (x, y) => { const dx = (x - cx) * f - hx0, dy = y - hy; return [dx * ca - dy * sa, dx * sa + dy * ca]; };   // 뚜껑 좌표: [경첩에서 앞으로, 아래로]
  S(cx - 44, top - 50, cx + 44, top + 6, MEAT, (x, y) => { const q = L(x, y), dx = (x - cx) * f - hx0; return dx < 3 || q[0] < 0 || q[1] < -3 || y > top + 3 || dx > 2 * w - 3 || q[0] > 2 * w - 3 ? -1 : 0.34 - dx / 90; });
  S(cx - w, top, cx + w, b - 3, WOOD, (x, y) => { const u = (x - cx) / w, v = (y - top) / 24; return Math.abs(u) > 1 - Math.max(0, v - 0.8) * 0.3 || v < 0 || v > 1 ? -1 : 0.56 - u * 0.2 - v * 0.2 - ((y - top) % 8 < 1 ? 0.32 : 0) + (((x * 7 + y * 31) | 0) % 13 == 0 ? 0.1 : 0); });
  for (const d of [-w + 4, w - 4]) S(cx + d - 4, top, cx + d + 4, b - 3, IRON, (x, y) => Math.abs(x - cx - d) > 3.2 || y < top || y > b - 4 ? -1 : 0.6 - (x - cx - d) * 0.09);
  S(cx - w - 1, top - 2, cx + w + 1, top + 5, GOLD, (x, y) => Math.abs(x - cx) > w + 0.5 || y < top - 1 || y > top + 4 ? -1 : 0.7 - (x - cx) / w * 0.18 - (y - top) * 0.06);
  const lidf = (x, y) => { const q = L(x, y), u = q[0] / (2 * w), v = -q[1] / 23; return u < 0 || u > 1 || v < 0 || v > Math.sqrt(Math.max(0, 1 - Math.pow(Math.abs(u * 2 - 1), 2.6))) * 0.98 + 0.02 ? null : [u, v, q]; };
  S(cx - 52, top - 60, cx + 52, top + 10, WOOD, (x, y) => { const q = lidf(x, y); return q ? 0.4 + q[1] * 0.42 - ((x - cx) / w) * 0.12 - ((q[1] * 23) % 8 < 1 ? 0.3 : 0) : -1; });
  S(cx - 52, top - 60, cx + 52, top + 10, GOLD, (x, y) => { const q = lidf(x, y); return q && q[1] < 0.2 ? 0.62 : -1; });
  S(cx - 52, top - 60, cx + 52, top + 10, IRON, (x, y) => { const q = lidf(x, y); return q && (Math.abs(q[0] - 0.86) < 0.06) && q[1] >= 0.2 ? 0.6 : -1; });
  const P = (d, dn) => { const dx = d * ca + dn * sa, dy = -d * sa + dn * ca; return [cx + f * (hx0 + dx), hy + dy]; };   // 뚜껑 좌표 → 화면
  if (a > 0.2) {   // 이빨: 뚜껑 아랫선은 뚜껑이 기운 대로
    for (const d of [18, 26, 34, 43]) { const p = P(d, 0), q = P(d + 1, d == 43 ? 13 : 9); c.shape(Math.min(p[0], q[0]) - 5, Math.min(p[1], q[1]) - 5, Math.max(p[0], q[0]) + 5, Math.max(p[1], q[1]) + 5, TOOTH, (x, y) => { const dx = q[0] - p[0], dy = q[1] - p[1], l = Math.hypot(dx, dy), t = ((x - p[0]) * dx + (y - p[1]) * dy) / l / l, n = Math.abs((x - p[0]) * dy - (y - p[1]) * dx) / l; return t < 0 || t > 1 || n > 3.6 * (1 - t * 0.85) ? -1 : 0.85 - t * 0.15; }); }
    for (const d of [-4, 5, 14, 21]) tooth(cx + f * d, top - 1, 3.2, d == 21 ? 11 : 8, true);
    const e = P(25, 0), y0 = (e[1] + top) / 2 + 1; if (a > 0.4) eye(e[0] - f * 2, y0 + 1, 4.8, f * 2);
  } else for (const d of [14, 21]) tooth(cx + f * d, top + 1, 3, 8, false);
  if (tongue) { const Ln = 26 + tongue * 14; S(cx - 56, top - 16, cx + 56, Y + FH, TONG, (x, y) => { const X0 = (x - cx) * f - w + 8; let best = -1; for (let t = 0; t <= 1.001; t += 0.04) { const px = t * Ln * 0.8, py = top - 5 + Math.sin(t * 2.6 - 0.5) * 3 + t * t * (24 + tongue * 4) - (top), rr = 5 - t * 1.6; const d = Math.hypot(X0 - px, y - top - py); if (d < rr) best = Math.max(best, 0.8 - t * 0.1 - (y - top - py) / rr * 0.24); } return best; }); }
}
function back(X, Y, o, h, st) {
  const cx = X + 48, b = Y + GY - h, w = 31, top = b - 27, lid = top - 3, S = c.shape.bind(c);
  claw(cx - 25 + st * 2, Y + GY - Math.max(0, st) * 4 - h * 0.4); claw(cx + 25 + st * 2, Y + GY + Math.min(0, st) * 4 - h * 0.4);
  S(cx - w, top, cx + w, b - 3, WOOD, (x, y) => { const u = (x - cx) / w, v = (y - top) / 24; return Math.abs(u) > 1 - Math.max(0, v - 0.8) * 0.25 || v < 0 || v > 1 ? -1 : 0.5 - (u - o * 0.3) * 0.18 - v * 0.2 - ((y - top) % 8 < 1 ? 0.3 : 0); });
  S(cx - w - 1, lid - 27, cx + w + 1, lid + 2, WOOD, (x, y) => { const u = (x - cx) / w, v = (lid + 1 - y) / 26; return Math.abs(u) > 1 || v < 0 || v > 1 - Math.pow(Math.abs(u), 5) * 0.4 ? -1 : 0.36 + v * 0.42 - (u - o * 0.3) * 0.18 - ((lid - y) % 8 < 1 ? 0.28 : 0); });
  for (const d of [-20, 20]) { S(cx + d - 4, lid - 26, cx + d + 4, b - 3, IRON, (x, y) => Math.abs(x - cx - d) > 3 || y < lid - 24 || y > b - 4 ? -1 : 0.6 - (x - cx - d) * 0.09 - (y - lid) * 0.006); S(cx + d - 6, lid - 4, cx + d + 6, lid + 5, IRON, ell(cx + d, lid + 0.5, 5.5, 4)); }
  for (const d of [-1, 1]) if (o * d >= 0) { tooth(cx + d * (w - 1), lid + 1, 3, 8, false); }
}
const wide = [0, 1, 2, 3, 4, 5, 6, 7];
const ROW = [{ g: 15, a: 0.5, h: 0, st: 0, t: 0.4 }, { g: 3, a: 0.1, h: 9, st: 1, t: 0 }, { g: 11, a: 0.36, h: 3, st: -1, t: 0.2 }, { g: 27, a: 0.95, h: 5, st: 0, t: 1 }];
ROW.forEach((q, r) => { for (const d of wide) { const X = d * FW, Y = r * FH;
  if (d == 0 || d == 4) side(X, Y, d == 4, q.a, q.h, q.st, q.t); else if (d < 4) front(X, Y, [0, 1, 0, -1][d], q.g, q.h, q.st, q.t); else back(X, Y, [0, 0, 0, 0, 0, -1, 0, 1][d], q.h, q.st); } });
png.write(R + 'art/enemies/mimic8.png', c);
const F = R + 'data/enemy_sprites.json', raw = fs.readFileSync(F, 'utf8'), cfg = JSON.parse(raw);
cfg.mimic = { src: 'res://art/enemies/mimic8.png', sc: 0.8, shw: 0.34, shy: 0.06, pose: { walk: 1, walk2: 2, atk: 3 }, rows: [0, 1, 2, 3].map(i => [i * FH, FH, FH - GY]) };
module.exports = { cfg, raw, F }; if (process.argv[2] == 'write') { let o = raw.trimEnd(); if (o.includes('"mimic"')) throw '이미 있음'; o = o.replace(/\s*\}$/, ''); fs.writeFileSync(F, o + ',\n "mimic": ' + JSON.stringify(cfg.mimic) + '\n}' + (raw.endsWith('\n') ? '\n' : '')); console.log('자료에 넣음'); }
