// PC판 게임 데이터(.pck)를 세 묶음으로 나눠요: code(코드·화면·수치·글꼴) · audio(소리) · art(그림)
// 쓰는 법: node tools/pack/split.js <full.pck> [나눈 파일을 둘 폴더]
//   폴더를 안 주면 묶음별 지문(hash)만 계산해서 JSON 으로 찍어요.
// 지문(hash) = 묶음 안 파일들의 (경로 + md5) 를 모아 만든 sha256 (data/packs.json 은 빼요: 그 안에 지문이 적히니까)
// .pck 구조 (Godot 4.7, 형식 4): 머리 112바이트 → 파일 내용(16바이트 맞춤) → 목록(개수 + [경로, 위치, 크기, md5, 표시])
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const SELF = 'data/packs.json';
const ALIGN = 16;

function read(file) {
	const buf = fs.readFileSync(file);
	if (buf.toString('latin1', 0, 4) !== 'GDPC') throw new Error('GDPC 가 아니에요: ' + file);
	const ver = buf.readUInt32LE(4);
	if (ver !== 4) throw new Error('모르는 pck 형식 ' + ver);
	const flags = buf.readUInt32LE(20);
	const base = Number(buf.readBigUInt64LE(24));
	const dir = Number(buf.readBigUInt64LE(32));
	let p = dir;
	const n = buf.readUInt32LE(p); p += 4;
	const ents = [];
	for (let i = 0; i < n; i++) {
		const l = buf.readUInt32LE(p); p += 4;
		const raw = buf.slice(p, p + l); p += l;
		const name = raw.toString('utf8').replace(/\0+$/, '');
		const off = Number(buf.readBigUInt64LE(p)); p += 8;
		const size = Number(buf.readBigUInt64LE(p)); p += 8;
		const md5 = buf.slice(p, p + 16); p += 16;
		const fl = buf.readUInt32LE(p); p += 4;
		if (fl !== 0) throw new Error('암호화·압축된 파일은 못 나눠요: ' + name);
		ents.push({ name, raw, off, size, md5, fl });
	}
	if (flags & ~2) throw new Error('모르는 pck 표시 ' + flags);
	return { buf, base, ents, head: buf.slice(0, 104) };
}

// 어느 묶음인지: 원래 파일 경로로 정해요 (.godot/imported 는 .import/.remap 에 적힌 원래 경로로)
function classify(pk) {
	const src = {};
	for (const e of pk.ents) {
		if (!/\.(import|remap)$/.test(e.name)) continue;
		const txt = pk.buf.toString('utf8', pk.base + e.off, pk.base + e.off + e.size);
		const orig = e.name.replace(/\.(import|remap)$/, '');
		for (const m of txt.matchAll(/res:\/\/(\.godot\/(?:imported|exported)\/[^"]+)/g)) src[m[1]] = orig;
	}
	const kind = (n) => (n.startsWith('art/') ? 'art' : n.startsWith('audio/') ? 'audio' : 'code');
	const out = { code: [], art: [], audio: [] };
	for (const e of pk.ents) {
		const owner = src[e.name] || e.name.replace(/\.(import|remap)$/, '');
		out[kind(owner)].push(e);
	}
	return out;
}

function hashOf(ents) {
	const h = crypto.createHash('sha256');
	for (const e of [...ents].sort((a, b) => (a.name < b.name ? -1 : 1))) {
		if (e.name === SELF) continue;
		h.update(e.name + '\n' + e.md5.toString('hex') + '\n');
	}
	return h.digest('hex');
}

function write(pk, ents, file) {
	const pad = (n) => (ALIGN - (n % ALIGN)) % ALIGN;
	let pos = 112;
	const parts = [];
	const head = Buffer.alloc(112);
	pk.head.copy(head, 0, 0, 104);
	parts.push(head);
	const dirEnts = [];
	for (const e of ents) {
		const data = pk.buf.slice(pk.base + e.off, pk.base + e.off + e.size);
		dirEnts.push({ e, off: pos - 112 });
		parts.push(data);
		pos += data.length;
		const z = pad(pos);
		if (z) { parts.push(Buffer.alloc(z)); pos += z; }
	}
	const dirOff = pos;
	const d = [Buffer.alloc(4)];
	d[0].writeUInt32LE(ents.length);
	for (const { e, off } of dirEnts) {
		const l = Buffer.alloc(4); l.writeUInt32LE(e.raw.length);
		const o = Buffer.alloc(8); o.writeBigUInt64LE(BigInt(off));
		const s = Buffer.alloc(8); s.writeBigUInt64LE(BigInt(e.size));
		const f = Buffer.alloc(4); f.writeUInt32LE(e.fl);
		d.push(l, e.raw, o, s, e.md5, f);
	}
	parts.push(...d);
	head.writeBigUInt64LE(112n, 24);              // 파일 내용 시작 (pck 시작 기준)
	head.writeBigUInt64LE(BigInt(dirOff), 32);    // 목록 위치
	fs.writeFileSync(file, Buffer.concat(parts));
}

function main() {
	const [src, outDir] = process.argv.slice(2);
	const pk = read(src);
	const g = classify(pk);
	const res = {};
	for (const k of ['code', 'audio', 'art']) {
		res[k] = { hash: hashOf(g[k]), files: g[k].length, mb: +(g[k].reduce((a, e) => a + e.size, 0) / 1e6).toFixed(1) };
		if (outDir) {
			fs.mkdirSync(outDir, { recursive: true });
			const f = path.join(outDir, k + '.pck');
			write(pk, g[k], f);
			res[k].size = fs.statSync(f).size;
			res[k].sha = crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
		}
	}
	console.log(JSON.stringify(res, null, 1));
}

if (require.main === module) main();
module.exports = { read, classify, hashOf, write };
