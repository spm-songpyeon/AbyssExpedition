// 만든 APK 검사: 서명 · 이름/버전/권한 · PC판에 든 파일이 다 들어 있는지 · 넣으면 안 되는 것이 없는지
// 쓰는 법 (저장소 맨 위에서): node tools/apk/check_apk.js
const fs = require('fs');
const { spawnSync } = require('child_process');
const ROOT = process.cwd().replace(/\\/g, '/'), AND = ROOT + '/tools/_shots/android', BT = AND + '/sdk/build-tools/35.0.1';
const APK = ROOT + '/export/AbyssExpedition.apk';
const run = (exe, a) => { const r = spawnSync(exe, a, { encoding: 'utf8', maxBuffer: 1 << 28 }); return (r.stdout || '') + (r.stderr || '') + (r.error ? String(r.error) : ''); };
console.log('크기', (fs.statSync(APK).size / 1048576).toFixed(1) + 'MB');
console.log('--- 서명\n' + run(AND + '/jdk/17/bin/java.exe', ['-jar', BT + '/lib/apksigner.jar', 'verify', '--verbose', '--print-certs', APK]).split('\n').filter((l) => /^Verif|Verified using v[23] |DN|SHA-256 digest|ERROR|DOES NOT/.test(l)).join('\n'));
console.log('--- 앱 정보\n' + run(BT + '/aapt2.exe', ['dump', 'badging', APK]).split('\n').filter((l) => /^package|sdkVersion|targetSdk|uses-permission|^application-label:|native-code|launchable|debuggable|^application:/i.test(l)).join('\n'));
// 압축 목록 읽기 (zip 끝의 목록)
const b = fs.readFileSync(APK); let e = b.length - 22; while (b.readUInt32LE(e) !== 0x06054b50) e--;
let p = b.readUInt32LE(e + 16); const n = b.readUInt16LE(e + 10); const files = {};
for (let i = 0; i < n; i++) { const l = b.readUInt16LE(p + 28), x = b.readUInt16LE(p + 30), c = b.readUInt16LE(p + 32); files[b.toString('utf8', p + 46, p + 46 + l)] = b.readUInt32LE(p + 24); p += 46 + l + x + c; }
const names = Object.keys(files), as = names.filter((f) => f.startsWith('assets/'));
const sum = (re) => (as.filter((f) => re.test(f)).reduce((s, f) => s + files[f], 0) / 1048576).toFixed(1) + 'MB';
console.log('--- 내용물', names.length + '개 · 소리', sum(/\.(oggvorbisstr|sample|mp3str|ogg|wav)$/), '· 그림', sum(/\.ctex$/), '· 엔진', (names.filter((f) => /\.so$/.test(f)).reduce((s, f) => s + files[f], 0) / 1048576).toFixed(1) + 'MB');
for (const f of ['scripts/mobile.gdc', 'scripts/boot.gdc', 'data/packs.json', 'data/patch.json', 'data/acts.json', 'project.binary']) console.log(files['assets/' + f] !== undefined ? '있음' : '없음!', f);
const src = fs.readdirSync('data').filter((f) => f.endsWith('.json')); const miss = src.filter((f) => files['assets/data/' + f] === undefined);
console.log('데이터', src.length + '개 중 빠진 것', miss.length, miss.join(' '));
const gd = fs.readdirSync('scripts').filter((f) => f.endsWith('.gd')); const mg = gd.filter((f) => files['assets/scripts/' + f + 'c'] === undefined && files['assets/scripts/' + f] === undefined);
console.log('코드', gd.length + '개 중 빠진 것', mg.length, mg.join(' '));
const badre = /keystore|password|apk_key|handover|_shots|\/tools\/|\/docs\/|playlog|모션|상점창|\.xlsx|\.mkv|\.mp4/i;
const bad = names.filter((f) => badre.test(f)); console.log('넣으면 안 되는 것', bad.length, bad.slice(0, 12).join(' | '));
