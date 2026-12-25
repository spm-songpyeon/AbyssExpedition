// 메인화면 배경 (1점 = 3px): 1막 바닥·벽 그림으로 짠 모닥불 터. node tools/sprite/mk_camp.js → art/menu/camp.png
// 모닥불 자리 = (380, 150). 벽 밑선은 그보다 위. scripts/menu_scene.gd 가 이 자리에 맞춰 놓아요
const path = require('path'), fs = require('fs'), png = require('./png.js'), A = path.join(__dirname, '../../art/'), C = A + 'field/cave/';
const T = n => png.read(C + n + '.png'), fl = T('t_floor'), di = T('t_dirt'), fa = T('t_face'), to = T('t_top'), we = T('t_web'), no = png.read(A + 'field/t_noise.png');
const m = (a, n) => ((Math.round(a) % n) + n) % n, at = (t, x, y, k) => t.px[(m(y, t.h) * t.w + m(x, t.w)) * 4 + k], nz = (x, y, k) => at(no, x, y, k) / 255, cl = (v, a, b) => Math.max(a, Math.min(b, v)), st = (a, b, x) => { x = cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); };
const W = 640, H = 480, FX = 380, FY = 150, WH = 62, px = Buffer.alloc(W * H * 4);
const base = x => Math.round(56 + Math.sin(x * 0.013 + 1.2) * 7 + (nz(x * 0.8, 40, 0) - 0.5) * 26 + Math.max(0, Math.abs(x - FX) - 190) * 0.16);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const b = base(x), k = b - y; let c = [0, 0, 0], f = 1; const P = t => [at(t, x, y, 0), at(t, x, y, 1), at(t, x, y, 2)];
  if (k <= 0) {   // 바닥
    const d = nz(x * 0.55 + 30, y * 0.7 + 90, 0) * 0.6 + nz(x, y, 1) * 0.28 + nz(x, y, 3) * 0.12 + st(26, 0, -k) * 0.2 - st(120, 30, Math.hypot(x - FX, (y - FY) * 1.4)) * 0.1; c = P(fl);
    if (d > 0.565) c = P(di); else if (d > 0.545) c = P(di).map(v => v * 0.78);
    f = 1 - 0.55 * st(24, 0, -k);
  } else if (k <= WH) {   // 벽 앞면 (위쪽 밝고 아래로 어둡게, 맨 위는 두툼한 턱)
    const r = WH - k; c = [0, 1, 2].map(q => at(fa, x, r + 8, q)); f = 1.02 - 0.42 * (r / WH); const lip = 5 + nz(x * 2, 9, 2) * 4;
    if (r < lip) { f = r < 1 ? 1.75 : 1.38; } else if (r < lip + 2) f *= 0.5;
    const w = at(we, x + 40, r, 3) / 255; if (r >= 3) c = c.map((v, q) => v + (205 - v) * w * 0.6);
    if (k < 3) f *= 0.6;
  } else { c = P(to); f = 0.95 * st(70, 0, k - WH); }
  const i = (y * W + x) * 4; for (let q = 0; q < 3; q++) px[i + q] = cl(Math.round(c[q] * f / 3) * 3, 0, 255); px[i + 3] = 255;
}
fs.mkdirSync(A + 'menu', { recursive: true }); png.write(A + 'menu/camp.png', { w: W, h: H, px }); console.log('camp.png', fs.statSync(A + 'menu/camp.png').size);
