// 아티팩트판 묶기: Godot 으로 "Artifact" 내보내기를 한 다음 실행해요
//   node tools/artifact/pack.js
// - tools/_shots/artifact/index.wasm · index.pck → 압축 → base64 글자 → data/<이름>.<번호>.txt 조각 + data/manifest.json
//   (공유할 때 Claude 가 검사할 수 있는 글자 파일로 올려야 해요: zip·mp3 는 검사가 안 돼서 초대가 막혀요)
// - 시동 스크립트 abyss_boot.js 복사
// - 배경음악 audio/bgm/*.mp3 → bgm/<이름>.txt (base64 글자. 게임 묶음에서는 빠져 있어요)
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const root = path.join(__dirname, '..', '..');
const out = path.join(root, 'tools', '_shots', 'artifact');
const PART = 6 * 1024 * 1024;   // 조각 하나 6MB 글자 (4의 배수)
const data = path.join(out, 'data');
fs.mkdirSync(data, { recursive: true });
const mfp = path.join(data, 'manifest.json');
const mf = fs.existsSync(mfp) ? JSON.parse(fs.readFileSync(mfp, 'utf8')) : {};
for (const n of ['index.wasm', 'index.pck']) {
	const p = path.join(out, n);
	if (!fs.existsSync(p)) continue;
	for (const f of fs.readdirSync(data)) if (f.startsWith(n + '.') && f.endsWith('.txt')) fs.unlinkSync(path.join(data, f));
	const raw = fs.readFileSync(p);
	const b64 = zlib.deflateRawSync(raw, { level: 9 }).toString('base64');
	const parts = Math.ceil(b64.length / PART);
	for (let i = 0; i < parts; i++) fs.writeFileSync(path.join(data, n + '.' + i + '.txt'), b64.slice(i * PART, (i + 1) * PART));
	mf[n] = { parts, size: raw.length };
	fs.unlinkSync(p);
	for (const x of ['.zip', '.gz']) if (fs.existsSync(p + x)) fs.unlinkSync(p + x);
}
fs.writeFileSync(mfp, JSON.stringify(mf));
if (fs.existsSync(path.join(out, 'assets.json'))) fs.unlinkSync(path.join(out, 'assets.json'));
// 아티팩트 검색용 설명 (제목 바로 뒤)
const html = path.join(out, 'index.html');
let h = fs.readFileSync(html, 'utf8');
if (!h.includes('claude:search')) h = h.replace('</title>', '</title>\n<meta name="claude:search" content="심연의 원정대: 마을에서 영웅과 빌드를 고르고 던전 막을 하나씩 내려가며 몬스터와 보스를 잡는 탑다운 액션 RPG예요. 마우스와 QWER 스킬로 싸우고 대장간에서 아이템을 사요. 디아블로·롤 같은 핵앤슬래시 원정 게임이에요.">');
fs.writeFileSync(html, h);
fs.copyFileSync(path.join(__dirname, 'abyss_boot.js'), path.join(out, 'abyss_boot.js'));
fs.mkdirSync(path.join(out, 'bgm'), { recursive: true });
for (const f of fs.readdirSync(path.join(root, 'audio', 'bgm')))
	if (f.endsWith('.mp3')) fs.writeFileSync(path.join(out, 'bgm', f.replace(/\.mp3$/, '.txt')), fs.readFileSync(path.join(root, 'audio', 'bgm', f)).toString('base64'));
for (const f of fs.readdirSync(path.join(out, 'bgm'))) if (f.endsWith('.mp3')) fs.unlinkSync(path.join(out, 'bgm', f));
const MB = (n) => (n / 1048576).toFixed(1) + 'MB';
let total = 0;
(function walk(d, pre) {
	for (const f of fs.readdirSync(d)) {
		const p = path.join(d, f), st = fs.statSync(p);
		if (st.isDirectory()) { walk(p, pre + f + '/'); continue; }
		total += st.size;
		if (st.size > 1048576) console.log((st.size > 32 * 1048576 ? '넘음 ' : '     ') + MB(st.size).padStart(8) + '  ' + pre + f);
	}
})(out, '');
console.log('합계 ' + MB(total));
