// 정면으로 그린 집을 비스듬히: 세로줄을 한 줄씩 밀어서 기울여요 (가로 선만 기울고 세로 선은 그대로라 도트가 안 뭉개져요)
//   node tools/sprite/tilt.js 원본.png 결과.png 기울기 [면 어둡게]   기울기 +: 오른쪽이 앞으로 나와요 · −: 왼쪽이 앞으로
const png = require('./png.js'); const [src, out, s0] = process.argv.slice(2), s = +s0, im = png.read(src), add = Math.ceil(Math.abs(s) * im.w), w = im.w, h = im.h + add, px = Buffer.alloc(w * h * 4);
for (let x = 0; x < w; x++) { const dy = Math.round(s > 0 ? x * s : (w - 1 - x) * -s); const near = s > 0 ? x / w : 1 - x / w, f = 0.88 + near * 0.16; for (let y = 0; y < im.h; y++) { const i = (y * w + x) * 4, o = ((y + dy) * w + x) * 4; for (let k = 0; k < 3; k++) px[o + k] = Math.min(255, im.px[i + k] * f); px[o + 3] = im.px[i + 3]; } }
png.write(out, { w, h, px }); console.log(out, w, h, '왼쪽 밑', im.h - 1 + Math.round(s > 0 ? 0 : w * -s), '오른쪽 밑', im.h - 1 + Math.round(s > 0 ? w * s : 0));
