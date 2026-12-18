// 렉·용량 줄이기: art/fx 그림 가져오기 설정을 가볍게 바꿔요 (원본 PNG 는 그대로)
//  - compress/mode=1 (손실 압축 WebP, 품질 0.85): 게임 파일(특히 웹판)이 작아져요
//  - process/size_limit=3072: 가로가 3072 보다 크면 줄여요 (한 칸 384px. 화면에서는 보통 그보다 작게 그려요)
// 새 그림을 art/fx 에 넣고 에디터로 한 번 가져온 뒤(.import 가 생긴 뒤) 실행: node tools/sprite/fx_import.js
// 그다음 godot --headless --path . --editor --quit 로 다시 가져와요
const fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '..', '..', 'art', 'fx');
let n = 0;
for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.png.import'))) {
  const p = path.join(dir, f);
  let s = fs.readFileSync(p, 'utf8');
  const o = s;
  s = s.replace(/compress\/mode=\d+/, 'compress/mode=1').replace(/compress\/lossy_quality=[\d.]+/, 'compress/lossy_quality=0.85').replace(/process\/size_limit=\d+/, 'process/size_limit=3072');
  if (s !== o) { fs.writeFileSync(p, s); n++; }
}
console.log('바꾼 설정:', n);
