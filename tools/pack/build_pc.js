// PC판 빌드를 한 번에: 묶음 지문(packs.json) → exe 2개 → 세 묶음(code·audio·art) + pc/manifest.json
// 쓰는 법 (저장소 맨 위에서): node tools/pack/build_pc.js [--out 폴더] [--seq 번호] [--no-exe]
//   --out   웹판 저장소에 올릴 pc 폴더를 만들 곳 (기본 tools/_shots/pc_out)
//   --seq   빌드 번호 (기본: 지금 시각). 번호가 큰 판이 새 판이에요
//   --no-exe  exe 는 안 만들어요 (시험용)
// 나온 pc 폴더를 웹판 저장소의 pc/ 로 통째로 바꿔 올리면, 이미 깔린 exe 들이 켤 때 바뀐 묶음만 받아요.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const sp = require('./split.js');

const GODOT = process.env.GODOT || 'D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe';
const PRESET = '심연의 원정대';
const PART = 45 * 1024 * 1024;   // GitHub 은 50MB 넘는 파일을 싫어해서 45MB 조각으로

const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d; };
const OUT = arg('--out', 'tools/_shots/pc_out');
const SEQ = parseInt(arg('--seq', String(Math.floor(Date.now() / 1000))), 10);
const EXE = !process.argv.includes('--no-exe');
const VER = (fs.readFileSync('project.godot', 'utf8').match(/config\/version="([^"]+)"/) || [])[1] || '0';
const TMP = path.join(OUT, '_tmp');

function godot(args) {
	execFileSync(GODOT, ['--headless', '--path', '.', ...args], { stdio: ['ignore', 'ignore', 'pipe'] });
}
function exportPack(file) {
	if (fs.existsSync(file)) fs.rmSync(file);
	godot(['--export-pack', PRESET, file]);
	if (!fs.existsSync(file)) throw new Error('내보내기 실패: ' + file);
}
function hashes(file) {
	const g = sp.classify(sp.read(file));
	return { code: sp.hashOf(g.code), audio: sp.hashOf(g.audio), art: sp.hashOf(g.art) };
}
// 뼈대 지문: 자동 업데이트로 덮어 쓸 수 없는 것 (project.godot 설정·클래스 목록·boot.gd). 바뀌면 exe 를 새로 받아야 해요
function coreOf(file) {
	const pk = sp.read(file);
	const h = crypto.createHash('sha256');
	h.update(fs.readFileSync('project.godot', 'utf8').replace(/\r/g, '').split('\n').filter((l) => !l.startsWith('config/version=')).join('\n'));
	for (const e of pk.ents.filter((e) => e.name.startsWith('scripts/boot.gd')).sort((a, b) => (a.name < b.name ? -1 : 1))) h.update(e.name + e.md5.toString('hex'));
	// 클래스 목록은 빌드마다 순서가 섞여서, 항목을 정렬해 넣어요
	const c = pk.ents.find((e) => e.name === '.godot/global_script_class_cache.cfg');
	if (c) {
		const txt = pk.buf.slice(pk.base + Number(c.off), pk.base + Number(c.off) + Number(c.size)).toString('utf8');
		h.update((txt.match(/\{[^{}]*\}/g) || []).sort().join('\n'));
	}
	return h.digest('hex');
}
let CORE = '';
function writePacksJson(h) {
	fs.writeFileSync('data/packs.json', JSON.stringify({ seq: SEQ, version: VER, core: CORE, hash: h }, null, 1) + '\n');
}

fs.mkdirSync(TMP, { recursive: true });
console.log(`판 ${VER} · 빌드 번호 ${SEQ}`);

// 1) 지문 먼저 (packs.json 은 지문 계산에서 빠지니 내용은 아무거나)
writePacksJson({});
exportPack(path.join(TMP, 'a.pck'));
const H = hashes(path.join(TMP, 'a.pck'));
CORE = coreOf(path.join(TMP, 'a.pck'));
console.log('뼈대', CORE.slice(0, 8));
console.log('지문', Object.entries(H).map(([k, v]) => k + ' ' + v.slice(0, 8)).join(' · '));

// 2) 지문을 적고 다시 내보내 세 묶음으로
writePacksJson(H);
exportPack(path.join(TMP, 'b.pck'));
const pk = sp.read(path.join(TMP, 'b.pck'));
const g = sp.classify(pk);
for (const k of Object.keys(H)) {
	if (sp.hashOf(g[k]) !== H[k]) throw new Error(k + ' 지문이 내보낼 때마다 달라요 (자동 업데이트를 쓸 수 없어요)');
}

// 3) exe 2개 (일반 · 테스트서버: 같은 파일, 이름만 달라요)
if (EXE) {
	const exe = 'export/심연의 원정대.exe';   // 자동 업데이트로 버전이 올라가도 어긋나지 않게 이름에 버전을 안 적어요
	godot(['--export-release', PRESET, exe]);
	fs.copyFileSync(exe, 'export/심연의 원정대 테스트서버.exe');
	console.log('exe:', exe, '+ 테스트서버');
}

// 4) 묶음을 조각내서 pc/ 에 + manifest.json
const PC = path.join(OUT, 'pc');
fs.rmSync(PC, { recursive: true, force: true });
fs.mkdirSync(PC, { recursive: true });
const man = { seq: SEQ, version: VER, core: CORE, packs: {} };
for (const k of ['code', 'audio', 'art']) {
	const f = path.join(TMP, k + '.pck');
	sp.write(pk, g[k], f);
	const buf = fs.readFileSync(f);
	const parts = [];
	for (let i = 0, n = 0; i < buf.length; i += PART, n++) {
		const name = `${k}-${H[k].slice(0, 12)}.pck.${n}`;
		fs.writeFileSync(path.join(PC, name), buf.slice(i, i + PART));
		parts.push(name);
	}
	man.packs[k] = { hash: H[k], size: buf.length, sha: crypto.createHash('sha256').update(buf).digest('hex'), parts };
	console.log(`${k}: ${(buf.length / 1e6).toFixed(1)}MB, 조각 ${parts.length}개`);
}
fs.writeFileSync(path.join(PC, 'manifest.json'), JSON.stringify(man, null, 1) + '\n');
fs.rmSync(TMP, { recursive: true, force: true });
console.log('끝:', PC);
