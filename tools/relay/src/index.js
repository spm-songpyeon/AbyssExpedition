// 심연의 원정대 — 멀티 중계 서버 (Cloudflare Workers + Durable Objects, 무료 요금제)
//
// 하는 일은 세 가지예요.
//   1) 방: wss://<주소>/room/<방코드 4글자>
//      같은 방 코드로 들어온 사람끼리 '내 상태 한 덩어리(presence)'를 주고받게 전달만 해요.
//      게임 계산은 하지 않아요 (몬스터는 지금처럼 방장 컴퓨터가 움직여요).
//      - 들어오면: {"hello":"내 표식","all":[[표식, 상태], ...]}  (방에 이미 있는 사람들의 마지막 상태)
//      - 누가 상태를 보내면 나머지에게: {"f":"보낸 사람 표식","p":상태}
//      - 누가 나가면: {"f":"표식","bye":1}
//      - 방이 가득 차면: {"err":"full"} 을 보내고 끊어요
//   2) 방 목록: GET /lobby → {"now":서버시각,"list":[{code,n,c,ep,diff,t}...]}
//               POST /lobby/<코드> (방장이 15초마다), DELETE /lobby/<코드> (방을 닫을 때)
//   3) 아이디 저장: POST /id/<동작>/<아이디> → account.js
//
// 무료 한도를 아끼려고:
//   - 웹소켓 '잠자기(Hibernation)' 방식을 써요: 아무도 말하지 않으면 서버가 잠들어 시간 요금이 안 쌓여요.
//   - 받은 상태는 풀어 보지 않고 글자 그대로 전달해요 (계산 시간 절약).
//   - 무료 한도를 넘으면 돈이 나가지 않고, 그날은 연결이 거절돼요.

import { DurableObject } from "cloudflare:workers";
import { idRoute, Account } from "./account.js";
export { Account };

const MAX_PEERS = 8;        // 게임은 6명까지. 다시 들어오는 중인 빈 자리까지 조금 여유
const MAX_MSG = 8000;       // 한 번에 받는 상태 크기 한도 (게임은 4KB 안으로 보내요)
const RATE = 60;            // 1초에 이보다 많이 보내면 끊어요 (게임은 1초에 20번까지)
const LOBBY_TTL = 40000;    // 40초 넘게 소식이 없는 방은 목록에서 빼요
const LOBBY_MAX = 300;
// 방 자리: 자동 (처음 들어온 사람이 접속한 Cloudflare 근처에 생겨요).
// 무료 요금제는 한국 접속을 미국 시애틀(SEA)로 보내서, 아시아(apac)로 지정하면 시애틀→아시아로 한 번 더 돌아 오히려 느려졌어요 (왕복 약 0.29초).
const WHERE = {};

const CORS = {
	"Access-Control-Allow-Origin": "*",
	"Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
	"Access-Control-Allow-Headers": "Content-Type",
};
// 방 묶음(ns): 게임이 ?ns=판이름 을 붙여요 (예: 0.1.3.1 · test-0.1.3.1). 묶음이 다르면 같은 방 코드라도 다른 방 · 다른 목록이에요
// → 테스트서버와 일반 판, 버전이 다른 판끼리는 절대 같은 방에 모이지 않아요
const nsOf = (url) => { const s = (url.searchParams.get("ns") || "").toLowerCase(); return /^[a-z0-9.\-]{1,24}$/.test(s) ? s : ""; };

const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { ...CORS, "Content-Type": "application/json" } });

export default {
	async fetch(req, env) {
		const url = new URL(req.url);
		if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
		const m = url.pathname.match(/^\/room\/([A-Za-z0-9]{4})$/);
		if (m) {
			if (req.headers.get("Upgrade") !== "websocket") return new Response("websocket only", { status: 426, headers: CORS });
			const code = m[1].toUpperCase();
			const ns = nsOf(url);
			return env.ROOM.get(env.ROOM.idFromName(ns ? ns + ":" + code : code), WHERE).fetch(req);
		}
		if (url.pathname === "/lobby" || url.pathname.startsWith("/lobby/"))
			return env.LOBBY.get(env.LOBBY.idFromName("main-auto:" + nsOf(url)), WHERE).fetch(req);
		const id = await idRoute(req, env, url);
		if (id) return id;
		if (url.pathname === "/") return new Response("abyss relay ok (auto, ns, id, 6p)", { headers: CORS });
		return new Response("not found", { status: 404, headers: CORS });
	},
	// 하루 한 번 (wrangler.toml 의 crons): 바뀐 저장을 비공개 GitHub 저장소에 백업
	async scheduled(ev, env, ctx) {
		ctx.waitUntil(env.ACCOUNT.get(env.ACCOUNT.idFromName("backup")).fetch("https://x/backup", { method: "POST" }));
	},
};

// ------------------------------------------------------------------ 방 하나
export class Room extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		this.pres = new Map();   // 표식 → 마지막 상태(글자 그대로). 서버가 잠들면 지워지지만, 게임이 1~2초마다 다시 보내요
		this.rate = new Map();   // 표식 → [이번 초 시작, 보낸 수]
	}

	async fetch(req) {
		const pair = new WebSocketPair();
		const [client, server] = Object.values(pair);
		this.ctx.acceptWebSocket(server);
		const live = this.ctx.getWebSockets().filter((w) => w !== server);
		if (live.length >= MAX_PEERS) {
			server.send('{"err":"full"}');
			server.close(1008, "full");
			return new Response(null, { status: 101, webSocket: client });
		}
		const label = crypto.randomUUID().slice(0, 8);
		server.serializeAttachment({ l: label });
		const all = [];
		for (const w of live) {
			const l = this._label(w);
			const p = l && this.pres.get(l);
			if (p) all.push("[" + JSON.stringify(l) + "," + p + "]");
		}
		server.send('{"hello":' + JSON.stringify(label) + ',"all":[' + all.join(",") + "]}");
		return new Response(null, { status: 101, webSocket: client });
	}

	_label(ws) {
		try { const a = ws.deserializeAttachment(); return a && a.l; } catch (e) { return null; }
	}

	_others(ws, text) {
		for (const w of this.ctx.getWebSockets()) {
			if (w === ws) continue;
			try { w.send(text); } catch (e) { }
		}
	}

	async webSocketMessage(ws, msg) {
		const label = this._label(ws);
		if (!label || typeof msg !== "string" || msg.length > MAX_MSG || msg[0] !== "{") return;
		const now = Date.now();
		const r = this.rate.get(label) || [now, 0];
		if (now - r[0] >= 1000) { r[0] = now; r[1] = 0; }
		if (++r[1] > RATE) { this.rate.delete(label); try { ws.close(1008, "too fast"); } catch (e) { } return; }
		this.rate.set(label, r);
		this.pres.set(label, msg);
		this._others(ws, '{"f":' + JSON.stringify(label) + ',"p":' + msg + "}");
	}

	async webSocketClose(ws) { this._bye(ws); }
	async webSocketError(ws) { this._bye(ws); }

	_bye(ws) {
		const label = this._label(ws);
		if (!label) return;
		this.pres.delete(label);
		this.rate.delete(label);
		this._others(ws, '{"f":' + JSON.stringify(label) + ',"bye":1}');
		try { ws.close(1000, "bye"); } catch (e) { }
	}
}

// ------------------------------------------------------------------ 방 목록 (하나만 있어요)
export class Lobby extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		this.rooms = new Map();   // 코드 → {n, c, ep, diff, s, t}. 서버가 잠들면 지워지지만 방장이 15초마다 다시 적어요
	}

	async fetch(req) {
		const url = new URL(req.url);
		const now = Date.now();
		for (const [k, v] of this.rooms) if (now - v.t > LOBBY_TTL) this.rooms.delete(k);
		if (req.method === "GET" && url.pathname === "/lobby") {
			const list = [];
			for (const [k, v] of this.rooms) list.push({ code: k, ...v });
			return json({ now, list });
		}
		const m = url.pathname.match(/^\/lobby\/([A-Za-z0-9]{4})$/);
		if (!m) return json({ err: "bad" }, 404);
		const code = m[1].toUpperCase();
		if (req.method === "DELETE") { this.rooms.delete(code); return json({ ok: 1 }); }
		if (req.method !== "POST") return json({ err: "bad" }, 405);
		const body = await req.text();
		if (body.length > 1000) return json({ err: "big" }, 413);
		let v;
		try { v = JSON.parse(body); } catch (e) { return json({ err: "json" }, 400); }
		if (!v || typeof v !== "object") return json({ err: "json" }, 400);
		if (!this.rooms.has(code) && this.rooms.size >= LOBBY_MAX) return json({ err: "full" }, 503);
		const out = { t: now };
		let n = 0;
		for (const k in v) {   // 짧은 값만 받아요 (이상한 글이 목록을 망치지 않게)
			if (++n > 10 || k.length > 8 || k === "t" || k === "code") continue;
			const x = v[k];
			if (typeof x === "number" && isFinite(x)) out[k] = x;
			else if (typeof x === "boolean") out[k] = x;
			else if (typeof x === "string") out[k] = x.slice(0, 24);
		}
		this.rooms.set(code, out);
		return json({ ok: 1 });
	}
}
