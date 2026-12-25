// 3·4·5막 바닥 그림: node tools/sprite/mk_tiles3.js [hell desert ice] → art/field/<막>/t_all.png (1024×1824)
// 막마다 세 가지 땅(0 · 1 · 2)을 한 장에 모아요. shaders/field3.gdshader 가 방과 통로마다 섞어서 그려요
//   hell   0 무너진 용의 신전 · 1 흑요석 섬 (2 자리는 용암 바다)
//   desert 0 바람 부는 모래 · 1 층진 붉은 협곡 · 2 갈라진 마른 땅
//   ice    0 얼어붙은 호수 · 1 얼음 덮인 돌 미궁 · 2 빙하 협곡
const T = require('./tile_lib.js'), SETS = require('./tile_sets.js'), path = require('path');
const { png, N, H, Q, mul, lerp, clamp, mod, cells } = T, R = path.join(__dirname, '../../art/field/');
const parts = k => { const o = {}; SETS[k]({ ...T, put: (n, f) => { o[n] = f; } }); return o; };
const tone = (f, t) => (x, y, w, h) => { const c = f(x, y, w, h); return [c[0] * t[0], c[1] * t[1], c[2] * t[2], c[3]]; };
// 자리: 이름 → [x, y, 폭, 높이]
const AT = { f0: [0, 0, 512, 512], f1: [512, 0, 512, 512], f2: [0, 512, 512, 512], over: [512, 512, 512, 512],
  dirt: [0, 1024, 256, 256], t0: [256, 1024, 256, 256], t1: [512, 1024, 256, 256], t2: [768, 1024, 256, 256],
  w0: [0, 1280, 256, 256], w1: [256, 1280, 256, 256], sea: [512, 1280, 256, 256], ex: [768, 1280, 256, 256],
  a0: [0, 1536, 512, 96], a1: [512, 1536, 512, 96], a2: [0, 1632, 512, 96], c0: [512, 1632, 512, 96], c1: [0, 1728, 512, 96], c2: [512, 1728, 512, 96] };
const none = () => [0, 0, 0, 0];

// 용암 바다 512: 식은 껍질 판 사이로 용암이 흘러요 (되풀이되는 티가 덜 나게 크게)
const sea512 = (x, y) => {
  const W = 512, wx = x + (N(x, y, W, W, 20, 22, 5) - 0.5) * 20, wy = y + (N(x, y, W, W, 20, 22, 7) - 0.5) * 15, c = cells(wx, wy, W, W, 9, 13, 90, { sy: 1.3, wt: 14, box: 0.05 }), g = N(x, y, W, W, 60, 68, 9), big = N(x, y, W, W, 4, 5, 11);
  const w = 1.2 + Math.max(0, big - 0.52) * 24;
  if (c.e < w * 0.35) return big > 0.62 ? [255, 206, 104] : [255, 160, 58]; if (c.e < w * 0.72) return [240, 116, 34]; if (c.e < w) return [204, 70, 22]; if (c.e < w + 2) return [118, 36, 20]; if (c.e < w + 5) return [84, 34, 26];
  const sk = Math.abs(N(x, y, W, W, 32, 36, 15) - 0.5); if (sk < 0.012 && c.id > 0.5) return [120, 40, 20];
  return mul([58, 32, 30], Q((c.l > 0.3 && c.e < w + 8 ? 1.28 : 1) * (0.84 + c.id * 0.36) * (g > 0.62 ? 1.1 : g < 0.3 ? 0.88 : 1)));
};
const MAKE = {
  hell() { const A = parts('h3'), B = parts('h4');
    return { f0: A.floor, f1: B.floor, f2: sea512, over: B.over, dirt: T.fine([78, 64, 62], { s: 9, peb: 34, pc: [106, 82, 74] }), t0: A.topf, t1: B.topf, t2: B.topf, w0: A.top, w1: B.top, sea: none, ex: none, a0: A.face, a1: B.face, a2: B.face, c0: A.cliff, c1: B.cliff, c2: B.cliff }; },
  desert() { const A = parts('d1'), B = parts('d2'), D = parts('d4'), k = [0.82, 0.8, 0.8], o = { f0: A.floor, f1: B.floor, f2: D.floor, over: A.over, dirt: B.dirt, t0: B.topf, t1: B.topf, t2: D.topf, w0: B.top, w1: B.top, sea: A.dirt, ex: D.top, a0: B.face, a1: B.face, a2: D.face, c0: B.cliff, c1: B.cliff, c2: D.cliff };
    for (const n in o) o[n] = tone(o[n], k); return o; },
  ice() { const A = parts('i1'), B = parts('i3'), D = parts('i4'), a = [0.62, 0.69, 0.8], b = [0.76, 0.82, 0.92], d = [0.68, 0.74, 0.82], s = [0.64, 0.71, 0.82];
    return { f0: tone(A.floor, a), f1: tone(B.floor, b), f2: tone(D.floor, d), over: none, dirt: tone(A.dirt, s), t0: tone(A.topf, s), t1: tone(B.topf, b), t2: tone(D.topf, d), w0: tone(A.top, s), w1: tone(A.top, s), sea: tone(D.sea, d), ex: tone(B.dirt, b), a0: tone(A.face, a), a1: tone(B.face, b), a2: tone(D.face, d), c0: tone(A.cliff, a), c1: tone(B.cliff, b), c2: tone(D.cliff, d) }; },
};
function make(k) {
  const W = 1024, Hh = 1824, px = Buffer.alloc(W * Hh * 4), o = MAKE[k]();
  for (const n in AT) { const [X, Y, w, h] = AT[n], f = o[n]; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const c = f(x, y, w, h), i = ((Y + y) * W + X + x) * 4; for (let q = 0; q < 3; q++) px[i + q] = clamp(Math.round(c[q]), 0, 255); px[i + 3] = c[3] === undefined ? 255 : clamp(Math.round(c[3] * 255), 0, 255); } }
  png.write(R + k + '/t_all.png', { w: W, h: Hh, px });
}
for (const k of process.argv.length > 2 ? process.argv.slice(2) : Object.keys(MAKE)) { const t = Date.now(); make(k); console.log('만듦', k, Date.now() - t + 'ms'); }
