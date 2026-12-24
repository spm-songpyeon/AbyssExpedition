// 안드로이드 설치 파일(APK) 만들기. 쓰는 법 (저장소 맨 위에서): node tools/apk/build_apk.js
// 도구(자바·안드로이드 SDK·따로 둔 Godot)는 tools/_shots/android 에, 서명 키는 apk_key 에 있어요 (둘 다 커밋하지 않아요).
// ⚠ apk_key 의 키로 서명해야 이미 깔린 앱 위에 덮어 깔 수 있어요. 잃어버리면 지우고 새로 깔아야 해요.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');
const ROOT = process.cwd().replace(/\\/g, '/');
const AND = ROOT + '/tools/_shots/android';
const KEY = ROOT + '/apk_key';
const STORE = KEY + '/abyss.keystore', PASS = KEY + '/password.txt', ALIAS = 'abyss';
const OUT = 'export/AbyssExpedition.apk';

fs.mkdirSync(KEY, { recursive: true });
fs.writeFileSync(KEY + '/.gitignore', '*\n');
fs.writeFileSync(KEY + '/.gdignore', '');
if (!fs.existsSync(STORE)) {
	if (fs.existsSync(PASS)) throw new Error('비밀번호 파일만 있고 키가 없어요: ' + PASS);
	fs.writeFileSync(PASS, crypto.randomBytes(24).toString('hex'));
	const r = spawnSync(AND + '/jdk/17/bin/keytool.exe', ['-genkeypair', '-keystore', STORE, '-storetype', 'PKCS12', '-alias', ALIAS, '-keyalg', 'RSA', '-keysize', '4096',
		'-validity', '18250', '-dname', 'CN=Abyss Expedition', '-storepass:file', PASS, '-keypass:file', PASS], { encoding: 'utf8' });
	if (r.status !== 0) throw new Error('키 만들기 실패: ' + r.stdout + r.stderr);
	console.log('서명 키를 새로 만들었어요:', STORE);
}
// 버전 번호(코드)는 늘 커져야 덮어 깔려요: 1970년부터 몇 분째인지로
const F = 'export_presets.cfg';
fs.writeFileSync(F, fs.readFileSync(F, 'utf8').replace(/^version\/code=\d+/m, 'version/code=' + Math.floor(Date.now() / 60000)));
if (fs.existsSync(OUT)) fs.rmSync(OUT);
const env = { ...process.env, GODOT_ANDROID_KEYSTORE_RELEASE_PATH: STORE, GODOT_ANDROID_KEYSTORE_RELEASE_USER: ALIAS, GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD: fs.readFileSync(PASS, 'utf8').trim(),
	JAVA_HOME: AND + '/jdk/17' };
const r = spawnSync(AND + '/godot/Godot_v4.7.2-stable_win64_console.exe', ['--headless', '--path', '.', '--export-release', 'Android', OUT], { encoding: 'utf8', env, maxBuffer: 1 << 28 });
const log = (r.stdout + r.stderr).split(env.GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD).join('****');
fs.writeFileSync('tools/_shots/apk_build.log', log);
console.log(log.split('\n').filter((l) => /ERROR|error:|WARNING|Cannot|not found/.test(l)).slice(0, 25).join('\n'));
if (!fs.existsSync(OUT)) throw new Error('APK 가 안 나왔어요 → tools/_shots/apk_build.log');
console.log('끝:', OUT, (fs.statSync(OUT).size / 1048576).toFixed(1) + 'MB');
