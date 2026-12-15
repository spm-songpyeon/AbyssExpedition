// vsheet.gd 가 만든 새 SD 그림 정보를 data/h2meta.json 의 <영웅>.v2 에 넣어요.
// 예전 그림 정보("a" 등)는 그대로 둬요. 예전 그림이 없는 영웅은 v2 만 들어가요.
// node tools/sprite/merge_v2.js <영웅 id> [<영웅 id> ...]
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..', '..');
const mp = path.join(root, 'data', 'h2meta.json');
const meta = JSON.parse(fs.readFileSync(mp, 'utf8'));
for (const h of process.argv.slice(2)) {
  const e = JSON.parse(fs.readFileSync(path.join(root, 'tools', '_shots', h + '_v2_meta.json'), 'utf8'));
  meta[h] = meta[h] || {};
  meta[h].v2 = { tex: e.tex, s: e.s, w8: e.a.w8, i8: e.a.i8 };
  console.log('h2meta.json:', h, '새 그림 넣음');
}
fs.writeFileSync(mp, JSON.stringify(meta));
