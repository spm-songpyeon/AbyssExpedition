// 작은 PNG 읽기·쓰기 (8비트 RGB / RGBA). 설치할 것 없이 node 만으로 써요
const zlib = require('zlib'), fs = require('fs');
function read(p) {
  const b = fs.readFileSync(p); let o = 8, w, h, ct, bd, id = [];
  while (o < b.length) {
    const n = b.readUInt32BE(o), t = b.toString('latin1', o + 4, o + 8), d = b.subarray(o + 8, o + 8 + n);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); bd = d[8]; ct = d[9]; if (d[12]) throw 'interlace'; }
    if (t === 'IDAT') id.push(d);
    o += 12 + n;
  }
  const ch = { 2: 3, 6: 4 }[ct]; if (!ch || bd !== 8) throw `형식 ${ct}/${bd}`;
  const z = zlib.inflateSync(Buffer.concat(id)), st = w * ch, r = Buffer.alloc(st * h);
  for (let y = 0; y < h; y++) {
    const f = z[y * (st + 1)], s = y * (st + 1) + 1, q = y * st;
    for (let x = 0; x < st; x++) {
      const a = x >= ch ? r[q + x - ch] : 0, u = y ? r[q + x - st] : 0, c = x >= ch && y ? r[q + x - st - ch] : 0;
      let v = z[s + x];
      if (f === 1) v += a; else if (f === 2) v += u; else if (f === 3) v += (a + u) >> 1;
      else if (f === 4) { const p = a + u - c, pa = Math.abs(p - a), pb = Math.abs(p - u), pc = Math.abs(p - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? u : c; }
      r[q + x] = v;
    }
  }
  const px = Buffer.alloc(w * h * 4);
  for (let i = 0, j = 0; i < w * h; i++, j += ch) { px[i * 4] = r[j]; px[i * 4 + 1] = r[j + 1]; px[i * 4 + 2] = r[j + 2]; px[i * 4 + 3] = ch === 4 ? r[j + 3] : 255; }
  return { w, h, px };
}
const T = new Int32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? -306674912 ^ (n >>> 1) : n >>> 1; return n; });
const crc = b => { let c = -1; for (const x of b) c = T[(c ^ x) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
function write(p, im) {
  const { w, h, px } = im, raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {   // 줄마다 바로 윗줄과의 차이로 (용량이 작아져요)
    const q = y * (w * 4 + 1); raw[q] = y ? 2 : 0;
    for (let x = 0; x < w * 4; x++) raw[q + 1 + x] = px[y * w * 4 + x] - (y ? px[(y - 1) * w * 4 + x] : 0);
  }
  const ck = (t, d) => { const b = Buffer.concat([Buffer.from(t, 'latin1'), d]), o = Buffer.alloc(b.length + 8); o.writeUInt32BE(d.length, 0); b.copy(o, 4); o.writeUInt32BE(crc(b), b.length + 4); return o; };
  const H = Buffer.alloc(13); H.writeUInt32BE(w, 0); H.writeUInt32BE(h, 4); H[8] = 8; H[9] = 6;
  fs.writeFileSync(p, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ck('IHDR', H), ck('IDAT', zlib.deflateSync(raw, { level: 9 })), ck('IEND', Buffer.alloc(0))]));
}
module.exports = { read, write };
