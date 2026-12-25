// pixelfx(MIT) 이펙트를 게임용 가로·세로 칸 그림으로 뽑아요 → art/obj/*.png + 칸 정보 출력
//   node tools/sprite/pfx_make.mjs <pixelfx 폴더> [이름,이름…]   (이름을 주면 그것만 다시 만들어요)
// - 옆에서 본 바닥선은 빼고 (정수·포털), 장수를 줄이고, 빈 테두리를 잘라요
// - 포털은 회색으로 뽑아서 게임에서 막 색을 입혀요 (shaders/portal_tint.gdshader)
// - 상자는 튀어나오는 금화를 빼고 (보상은 열기 연출이 보여줘요) 마지막에 빈 상자 1칸을 붙여요
import { pathToFileURL } from 'node:url';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
const LIB = process.argv[2], ONLY = (process.argv[3] || '').split(',').filter(Boolean), OUT = 'art/obj';
const imp = (p) => import(pathToFileURL(join(LIB, p)).href);
const { renderFrames, canvas } = await imp('tools/lib/fxlib.mjs');
mkdirSync(OUT, { recursive: true });

// 상자: 금화·보석 빼기 + 빈 속 (globalThis.PFX_EMPTY)
let cs = readFileSync(join(LIB, 'src/fx/pickups/chest-open.js'), 'utf8');
const rep = (a, b) => { if (cs.split(a).length !== 2) throw new Error('못 찾음: ' + a); cs = cs.replace(a, b); };
rep('i < n + 4; i++', 'i < n; i++');
rep('function paintHoard(C, W, g) {', 'function paintHoard(C, W, g) {\n  if (globalThis.PFX_EMPTY) { for (let y = -13; y <= -10; y++) for (let x = -HW; x < HW; x++) L.set(x, y, W[y === -13 ? 1 : 0]); return; }');
writeFileSync(join(LIB, 'src/fx/pickups/_chest_game.js'), cs);

// 바닥선(발밑 가로줄) 점은 안 찍어요
const noFloor = (p) => new Proxy(p, { get(t, k) {
  const v = t[k];
  if (k === 'dot') return (x, y, ...r) => (y === 0 || y === 1 ? undefined : v.call(t, x, y, ...r));
  return typeof v === 'function' ? v.bind(t) : v;
} });

const GREY = ['#101010', '#262626', '#444444', '#666666', '#858585', '#a8a8a8', '#dcdcdc', '#ffffff'];
const orb = await imp('src/fx/arcane/arcane-orb.js'), portal = await imp('src/fx/arcane/portal.js');
const fire = await imp('src/fx/fire/campfire.js'), chest = await imp('src/fx/pickups/_chest_game.js');
// 맵 소품 (3·4·5막): 빛은 게임이 비추니까 그림에는 넣지 않아요 (light 0)
const LAVA = ['#2a0d0c', '#6a1a10', '#a82c0e', '#d9500f', '#f07a1c', '#ffa53a', '#ffd873', '#fff3c4'];
const COLD = ['#0b1a3a', '#17407a', '#2768b0', '#3f9ade', '#6cc8f4', '#a8ecff', '#dcfbff', '#ffffff'];
const [brazier, torch, geyser] = await Promise.all(['fire/brazier', 'fire/torch', 'water/geyser'].map((n) => imp(`src/fx/${n}.js`)));
const JOBS = [
  { id: 'brazier', mod: brazier, fps: 8, o: { light: 0, iron: ['#120a0c', '#2a1a1c', '#46302e', '#6b4a42', '#94705c'] } },
  { id: 'torch', mod: torch, fps: 8, o: { light: 0 } },
  { id: 'torch_ice', mod: torch, fps: 8, o: { light: 0, palette: COLD } },
  { id: 'geyser', mod: geyser, fps: 9, o: { light: 0, palette: LAVA, height: 66 } },
  { id: 'fire', mod: fire, fps: 12, o: { light: 0.55 } },
  { id: 'orb', mod: { ...orb, drawBack: (p, t, o) => orb.drawBack(noFloor(p), t, o) }, fps: 12.5, o: { light: 0.7 } },
  { id: 'portal', mod: { ...portal, drawBack: () => {} }, fps: 12.5, o: { palette: GREY, light: 0.6 } },
  { id: 'chest', mod: chest, fps: 30, pick: (i) => i % 2 === 0 && i <= 50, o: { coins: 0 }, empty: 98 },
];
const info = {};
for (const J of JOBS) {
  if (ONLY.length && !ONLY.includes(J.id)) continue;
  const go = () => renderFrames({ id: J.id, mod: J.mod, meta: J.mod.meta }, { fps: J.fps, options: J.o, actor: false });
  const r = go();
  let fr = r.frames.map((f) => f.clear).filter((_, i) => !J.pick || J.pick(i));
  if (J.empty) { globalThis.PFX_EMPTY = true; fr.push(go().frames[J.empty].clear); globalThis.PFX_EMPTY = false; }
  // 모든 칸을 합쳐 그림이 있는 네모만
  let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
  for (const f of fr) for (let y = 0; y < r.h; y++) for (let x = 0; x < r.w; x++) if (f[(y * r.w + x) * 4 + 3] > 7) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  const w = x1 - x0 + 1, h = y1 - y0 + 1, n = fr.length, cols = Math.ceil(Math.sqrt((n * h) / w)), rows = Math.ceil(n / cols);
  const img = canvas(cols * w, rows * h, [0, 0, 0, 0]);
  fr.forEach((f, i) => {
    const c = new Uint8ClampedArray(w * h * 4);
    for (let y = 0; y < h; y++) c.set(f.subarray(((y + y0) * r.w + x0) * 4, ((y + y0) * r.w + x0 + w) * 4), y * w * 4);
    img.paste(c, w, h, (i % cols) * w, Math.floor(i / cols) * h);
  });
  const png = img.png();
  writeFileSync(`${OUT}/${J.id}.png`, png);
  const [ox, oy] = J.mod.meta.origin;
  info[J.id] = { w, h, ox: ox - x0, oy: oy - y0, n, cols, fps: J.fps };
  console.log(`"${J.id}": {"w": ${w}, "h": ${h}, "ox": ${ox - x0}, "oy": ${oy - y0}, "n": ${n}, "cols": ${cols}, "fps": ${J.fps}},  # ${cols * w}x${rows * h} ${(png.length / 1024) | 0}KB`);
}
