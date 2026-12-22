// 심연의 원정대 — 아이디 저장 (아이디마다 저장 슬롯 3칸)
//
//   POST /id/<동작>/<아이디>   (내용은 JSON 글자)
//     new    {pw}                 새 아이디            → {token, rec 복구 코드, slots}
//     in     {pw}                 들어가기             → {token, slots}
//     reset  {rec, pw}            복구 코드로 비밀번호 바꾸기 → {token, rec 새 복구 코드, slots} (다른 기기는 모두 나가져요)
//     get    {token, seqs}        저장 3칸 읽기 (번호가 같은 칸은 내용을 빼고 보내요) → {slots}
//     put    {token, slot, base, d}  저장. 그 사이 다른 기기가 저장했으면 409 {cur} → 게임이 합쳐서 다시 보내요
//     out    {token}              이 기기에서 나가기
//
// 안전:
//   - 비밀번호 글자는 서버에 오지 않아요. 게임이 한 번 섞은 값(pw)을 보내고, 서버는 그걸 소금을 쳐서 10만 번 더 섞은 값만 남겨요.
//   - 들어와 있다는 표(token)와 복구 코드도 섞은 값만 남겨요.
//   - 비밀번호를 5번 틀리면 그 인터넷 주소는 10분, 한 시간에 60번 틀리면 그 아이디는 모두가 기다려야 해요.
// 백업: 저장이 바뀐 아이디만 모아 두었다가 하루 한 번 비공개 GitHub 저장소에 올려요 (wrangler.toml 의 crons · BACKUP_REPO).
//   비밀 칸 BACKUP_TOKEN 이 없으면 쉬어요. 비밀번호·복구 코드는 섞은 값도 올리지 않고, 저장 코드만 올려요.
//   되살리기: 그 파일의 AE1- 로 시작하는 글자를 게임의 "저장 코드로 불러오기"에 붙여 넣으면 돼요.
//   - 저장 내용(d)은 게임이 만든 저장 코드 글자 그대로예요. 서버는 풀어 보지 않아요.

import { DurableObject } from "cloudflare:workers";

const SLOTS = 3;
const MAX_D = 400000;        // 저장 한 칸 글자 수 한도
const MAX_TOKENS = 10;       // 한 아이디로 들어와 있을 수 있는 기기 수 (넘으면 가장 오래 안 쓴 기기부터 나가져요)
const TOKEN_DAYS = 180;      // 이만큼 안 쓰면 다시 들어가야 해요
const BAD_IP = 5, BAD_IP_MS = 10 * 60000;
const BAD_ALL = 60, BAD_ALL_MS = 60 * 60000;
const NEW_IP = 10, NEW_IP_MS = 60 * 60000;   // 한 인터넷 주소에서 한 시간에 만들 수 있는 아이디 수
const DAY = 86400000;
const BACKUP_MAX = 200;      // 한 번에 백업할 아이디 수

export const CORS = {
	"Access-Control-Allow-Origin": "*",
	"Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
	"Access-Control-Allow-Headers": "Content-Type",
};
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { ...CORS, "Content-Type": "application/json", "Cache-Control": "no-store" } });

const enc = new TextEncoder();
const hex = (buf) => [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, "0")).join("");
const sha = async (s) => hex(await crypto.subtle.digest("SHA-256", enc.encode(s)));
const rnd = (n) => hex(crypto.getRandomValues(new Uint8Array(n)));
const slow = async (pw, salt) => {
	const k = await crypto.subtle.importKey("raw", enc.encode(pw), "PBKDF2", false, ["deriveBits"]);
	return hex(await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: enc.encode(salt), iterations: 100000 }, k, 256));
};
// 앞에서부터 몇 글자가 맞았는지 걸린 시간으로 알 수 없게, 끝까지 다 견줘요
const same = (a, b) => {
	if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
	let x = 0;
	for (let i = 0; i < a.length; i++) x |= a.charCodeAt(i) ^ b.charCodeAt(i);
	return x === 0;
};
const ABC = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";   // 헷갈리는 0·O·1·I·L 은 뺐어요
const newRec = () => {
	let s = "";
	while (s.length < 16) for (const x of crypto.getRandomValues(new Uint8Array(24))) if (x < 248 && s.length < 16) s += ABC[x % 31];
	return s.match(/.{4}/g).join("-");
};
const recKey = (s) => String(s || "").toUpperCase().replace(/[^A-Z0-9]/g, "");

/// 주소 → 아이디 하나를 맡는 칸으로 보내요. 아이디 이야기가 아니면 null
export async function idRoute(req, env, url) {
	const m = url.pathname.match(/^\/id\/(new|in|reset|get|put|out)\/([a-z0-9_]{4,16})$/);
	if (!m) return url.pathname.startsWith("/id/") ? json({ err: "bad" }, 404) : null;
	if (req.method !== "POST") return json({ err: "bad" }, 405);
	if (+(req.headers.get("Content-Length") || 0) > MAX_D + 2000) return json({ err: "big" }, 413);
	const at = (n) => env.ACCOUNT.get(env.ACCOUNT.idFromName(n));
	if (m[1] === "new") {
		const ok = await at("ip:" + (req.headers.get("CF-Connecting-IP") || "?")).fetch("https://x/limit", { method: "POST" });
		if (ok.status !== 200) return ok;
	}
	return at("id:" + m[2]).fetch(req);
}

export class Account extends DurableObject {
	async fetch(req) {
		const op = new URL(req.url).pathname.split("/");
		if (op[1] === "limit") return this.limit();
		if (op[1] === "mark") return this.mark(op[2]);
		if (op[1] === "dump") return this.dump();
		if (op[1] === "backup") return this.backup();
		const text = await req.text();
		if (text.length > MAX_D + 2000) return json({ err: "big" }, 413);
		let q;
		try { q = JSON.parse(text); } catch (e) { return json({ err: "json" }, 400); }
		if (!q || typeof q !== "object") return json({ err: "json" }, 400);
		// 한 아이디의 일은 한 번에 하나씩 (두 기기가 동시에 저장해도 순서대로)
		return this.ctx.blockConcurrencyWhile(() => this.run(op[2], op[3], q, req.headers.get("CF-Connecting-IP") || "?"));
	}

	async limit() {
		const now = Date.now();
		const v = (await this.ctx.storage.get("new")) || { n: 0, t: now };
		if (now - v.t > NEW_IP_MS) { v.n = 0; v.t = now; }
		if (v.n >= NEW_IP) return json({ err: "wait", s: Math.ceil((v.t + NEW_IP_MS - now) / 1000) }, 429);
		v.n++;
		await this.ctx.storage.put("new", v);
		return json({ ok: 1 });
	}

	async run(op, id, q, ip) {
		const st = this.ctx.storage;
		const acc = await st.get("acc");
		const now = Date.now();
		if (op === "new") {
			if (acc) return json({ err: "taken" }, 409);
			if (!okPw(q.pw)) return json({ err: "pw" }, 400);
			return this.setPw({ id, made: now }, q.pw);
		}
		if (op === "in" || op === "reset") {
			const wait = await this.blocked(ip, now);
			if (wait > 0) return json({ err: "wait", s: Math.ceil(wait / 1000) }, 429);
			const good = op === "in"
				? same(await slow(String(q.pw || ""), acc ? acc.salt : "none"), acc ? acc.hash : "-")
				: !!acc && same(await sha(recKey(q.rec)), acc.rec);
			if (!good) { await this.wrong(ip, now); return json({ err: op === "in" ? "wrong" : "rec" }, 401); }
			await st.delete("bad");
			if (op === "in") return json({ ok: 1, token: await this.newToken(now), slots: await this.slots([]) });
			if (!okPw(q.pw)) return json({ err: "pw" }, 400);
			await st.delete("tok");   // 비밀번호를 바꾸면 모든 기기에서 나가져요
			return this.setPw(acc, q.pw);
		}
		// 여기부터는 들어와 있는 기기만
		const tok = (await st.get("tok")) || {};
		const th = await sha(String(q.token || ""));
		const t = acc && tok[th];
		if (!t || now - t > TOKEN_DAYS * DAY) return json({ err: "out" }, 401);
		if (op === "out") { delete tok[th]; await st.put("tok", tok); return json({ ok: 1 }); }
		if (now - t > DAY) { tok[th] = now; await st.put("tok", tok); }   // 마지막으로 쓴 날 (하루 한 번만 적어요)
		if (op === "get") return json({ ok: 1, slots: await this.slots(Array.isArray(q.seqs) ? q.seqs : []) });
		if (op === "put") {
			const i = q.slot;
			if (!Number.isInteger(i) || i < 0 || i >= SLOTS) return json({ err: "slot" }, 400);
			if (q.d !== null && (typeof q.d !== "string" || !q.d.startsWith("AE1-"))) return json({ err: "d" }, 400);
			if (q.d && q.d.length > MAX_D) return json({ err: "big" }, 413);
			const cur = (await st.get("s" + i)) || { seq: 0, ts: 0, d: null };
			if (q.base !== cur.seq) return json({ err: "old", cur }, 409);
			const v = { seq: cur.seq + 1, ts: now, d: q.d };
			await st.put("s" + i, v);
			if (!acc.mk) {   // 다음 백업에 넣어 달라고 한 번만 알려요
				acc.mk = 1;
				await st.put("acc", acc);
				try { await this.env.ACCOUNT.get(this.env.ACCOUNT.idFromName("backup")).fetch("https://x/mark/" + id, { method: "POST" }); } catch (e) { acc.mk = 0; await st.put("acc", acc); }
			}
			return json({ ok: 1, seq: v.seq });
		}
		return json({ err: "bad" }, 404);
	}

	// ---- 백업 ("backup" 이라는 칸 하나가 맡아요)
	async mark(id) {
		const d = (await this.ctx.storage.get("dirty")) || {};
		d[id] = 1;
		await this.ctx.storage.put("dirty", d);
		return json({ ok: 1 });
	}

	async dump() {
		const acc = await this.ctx.storage.get("acc");
		if (!acc) return json({ err: "none" }, 404);
		if (acc.mk) { acc.mk = 0; await this.ctx.storage.put("acc", acc); }
		return json({ id: acc.id, slots: await this.slots([]) });
	}

	async alarm() { await this.backup(); }

	async backup() {
		const env = this.env, st = this.ctx.storage;
		if (!env.BACKUP_TOKEN || !env.BACKUP_REPO) return json({ off: 1 });
		const all = Object.keys((await st.get("dirty")) || {});
		const ids = all.slice(0, BACKUP_MAX);
		if (!ids.length) return json({ n: 0 });
		const take = (await st.get("dirty")) || {};
		for (const k of ids) delete take[k];   // 먼저 빼 두고 (올리는 사이에 또 저장하면 다시 들어와요)
		await st.put("dirty", take);
		try {
			const tree = [];
			for (const id of ids) {
				const r = await env.ACCOUNT.get(env.ACCOUNT.idFromName("id:" + id)).fetch("https://x/dump", { method: "POST" });
				if (r.status !== 200) continue;
				const v = await r.json();
				tree.push({ path: "saves/" + id[0] + "/" + id + ".json", mode: "100644", type: "blob", content: JSON.stringify({ id, slots: v.slots.map((s, i) => ({ slot: i + 1, saved: s.ts ? new Date(s.ts).toISOString() : "", code: s.d })) }, null, 1) + "\n" });
			}
			const gh = async (method, path, body) => {
				const r = await fetch((env.BACKUP_API || "https://api.github.com") + "/repos/" + env.BACKUP_REPO + "/git/" + path, { method, body: body && JSON.stringify(body), headers: { Authorization: "Bearer " + env.BACKUP_TOKEN, Accept: "application/vnd.github+json", "User-Agent": "save-backup", "Content-Type": "application/json" } });
				if (!r.ok) throw new Error("github " + r.status + " " + path.split("/")[0]);
				return r.json();
			};
			const head = (await gh("GET", "ref/heads/main")).object.sha;
			const base = (await gh("GET", "commits/" + head)).tree.sha;
			const t = await gh("POST", "trees", { base_tree: base, tree });
			const c = await gh("POST", "commits", { message: "저장 백업 " + new Date().toISOString().slice(0, 10) + " (" + tree.length + "개)", tree: t.sha, parents: [head] });
			await gh("PATCH", "refs/heads/main", { sha: c.sha });
			if (all.length > ids.length) await st.setAlarm(Date.now() + 60000);   // 남은 건 1분 뒤에 이어서
			return json({ n: tree.length, left: all.length - ids.length });
		} catch (e) {   // 실패하면 다시 넣어 두고 다음 날 또 해요
			const back = (await st.get("dirty")) || {};
			for (const k of ids) back[k] = 1;
			await st.put("dirty", back);
			console.log("백업 실패: " + e.message);
			return json({ err: e.message }, 502);
		}
	}

	async setPw(acc, pw) {
		const rec = newRec();
		acc.salt = rnd(16);
		acc.hash = await slow(pw, acc.salt);
		acc.rec = await sha(recKey(rec));
		await this.ctx.storage.put("acc", acc);
		return json({ ok: 1, token: await this.newToken(Date.now()), rec, slots: await this.slots([]) });
	}

	async newToken(now) {
		const tok = (await this.ctx.storage.get("tok")) || {};
		const t = rnd(32);
		tok[await sha(t)] = now;
		const ks = Object.keys(tok).sort((a, b) => tok[b] - tok[a]);
		for (const k of ks.slice(MAX_TOKENS)) delete tok[k];
		await this.ctx.storage.put("tok", tok);
		return t;
	}

	async slots(seqs) {
		const out = [];
		for (let i = 0; i < SLOTS; i++) {
			const v = (await this.ctx.storage.get("s" + i)) || { seq: 0, ts: 0, d: null };
			out.push(seqs[i] === v.seq ? { seq: v.seq, same: 1 } : v);
		}
		return out;
	}

	// 틀린 횟수: 인터넷 주소는 섞은 앞 글자만 남겨요
	async blocked(ip, now) {
		const b = await this.ctx.storage.get("bad");
		if (!b) return 0;
		const mine = b.ip[(await sha("ip:" + ip)).slice(0, 12)];
		let w = 0;
		if (mine && mine[0] >= BAD_IP) w = mine[1] + BAD_IP_MS - now;
		if (b.n >= BAD_ALL) w = Math.max(w, b.t + BAD_ALL_MS - now);
		return Math.max(0, w);
	}

	async wrong(ip, now) {
		const b = (await this.ctx.storage.get("bad")) || { n: 0, t: now, ip: {} };
		if (now - b.t > BAD_ALL_MS) { b.n = 0; b.t = now; }
		b.n++;
		for (const k in b.ip) if (now - b.ip[k][1] > BAD_IP_MS) delete b.ip[k];
		const k = (await sha("ip:" + ip)).slice(0, 12);
		b.ip[k] = [((b.ip[k] || [0])[0]) + 1, now];
		await this.ctx.storage.put("bad", b);
	}
}

// 게임이 보내는 비밀번호는 늘 sha256 모양(16진수 64글자)이에요
function okPw(p) { return typeof p === "string" && /^[0-9a-f]{64}$/.test(p); }
