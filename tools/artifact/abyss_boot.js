// 심연의 원정대 — 아티팩트판 시동 스크립트 (Godot 엔진보다 먼저 실행돼요)
// 아티팩트를 다른 사람과 공유하려면 올린 파일을 Claude 가 검사할 수 있어야 해요 (zip·mp3 같은 파일은 검사가 안 돼요).
// 그래서 엔진(index.wasm)·게임 묶음(index.pck)은 압축한 뒤 base64 글자로 바꿔 data/*.txt 조각으로 올리고, 여기서 다시 붙여 풀어요.
// 조각 수는 data/manifest.json 에 적혀 있어요.
// 배경음악은 bgm/<이름>.txt (mp3 를 base64 글자로) 로 따로 올려요: 게임이 abyssFetchB64 로 하나씩 받아 가요.
// 그리는 픽셀 수 제한: 요즘 휴대폰은 화면이 아주 촘촘해서(가로 2500 이상) 그대로 그리면 컴퓨터보다 3배 넘게 그려요.
// 휴대폰·태블릿은 약 110만, 컴퓨터는 약 210만(1080p) 픽셀까지만 그리고 화면에 맞게 늘려요. 게임이 보여 주는 넓이는 그대로예요
(function () {
	try {
		const d = Object.getOwnPropertyDescriptor(window, 'devicePixelRatio');
		const real = d && d.get ? function () { return d.get.call(window) || 1; } : (function (v) { return function () { return v; }; })(window.devicePixelRatio || 1);
		const phone = navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches;
		const MAX = phone ? 1.1e6 : 2.1e6;
		Object.defineProperty(window, 'devicePixelRatio', { configurable: true, get: function () {
			return Math.min(real(), Math.sqrt(MAX / Math.max(1, window.innerWidth * window.innerHeight)));
		} });
	} catch (_) {}
})();
(function () {
	'use strict';
	const realFetch = window.fetch.bind(window);

	async function inflate(bytes) {
		const ds = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
		return await new Response(ds).arrayBuffer();
	}

	function b64bytes(s) {
		const bin = atob(s.replace(/\s+/g, ''));
		const u = new Uint8Array(bin.length);
		for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i);
		return u;
	}

	// 새 버전을 올리면 조각 이름은 같고 내용만 바뀌어요. 브라우저가 예전 조각을 기억해 섞어 쓰면 풀리지 않아서,
	// 늘 서버에 바뀌었는지 물어봐요 (안 바뀌었으면 기억한 것을 그대로 써서 빨라요)
	const FRESH = { cache: 'no-cache' };
	const manifest = realFetch('data/manifest.json', FRESH).then((r) => (r.ok ? r.json() : null)).catch(() => null);

	// data/<이름>.<번호>.txt 조각을 모두 받아 이어 붙이고 풀어요
	async function loadPacked(name) {
		const mf = await manifest;
		const n = mf && mf[name];
		if (!n) return null;
		const parts = await Promise.all(Array.from({ length: n.parts }, (_, i) => realFetch('data/' + name + '.' + i + '.txt', FRESH).then((r) => { if (!r.ok) throw new Error(r.status); return r.text(); })));
		const bytes = parts.map(b64bytes);
		const all = new Uint8Array(bytes.reduce((a, b) => a + b.length, 0));
		let o = 0;
		for (const b of bytes) { all.set(b, o); o += b.length; }
		return await inflate(all);
	}

	window.fetch = function (input, init) {
		const url = typeof input === 'string' ? input : (input && input.url) || '';
		const m = url.match(/(^|\/)(index\.(wasm|pck))(\?|$)/);
		if (m) {
			return loadPacked(m[2]).then((b) => {
				if (!b) return realFetch(input, init);   // 조각이 없으면 원래 파일
				return new Response(b, { status: 200, headers: { 'Content-Type': 'application/wasm', 'Content-Length': String(b.byteLength) } });
			});
		}
		return realFetch(input, init);
	};

	// 게임이 부르는 것: 파일을 받아 base64 글자로 돌려줘요 (실패하면 빈 글자)
	window.abyssFetchB64 = function (url, cb) {
		const txt = url.replace(/\.mp3$/, '.txt');   // 음악은 이미 base64 글자로 올려 두었어요
		if (txt !== url) {
			realFetch(txt, FRESH).then((r) => { if (!r.ok) throw new Error(String(r.status)); return r.text(); })
				.then((s) => cb(url, s.replace(/\s+/g, ''))).catch(() => cb(url, ''));
			return;
		}
		realFetch(url)
			.then((r) => { if (!r.ok) throw new Error(String(r.status)); return r.arrayBuffer(); })
			.then((buf) => {
				const u = new Uint8Array(buf);
				let s = '';
				for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
				cb(url, btoa(s));
			})
			.catch(() => cb(url, ''));
	};
})();

// ======================================================================
// 멀티플레이 · 방 목록 · 우편함 (게임이 window.abyssNet 을 불러요)
//
// - 연결: Claude 아티팩트의 room 기능. 같은 방 코드로 들어온 사람끼리 'presence'(내 상태 한 덩어리)로 주고받아요.
//   presence 는 마지막 값만 전해지고 중간 값은 건너뛸 수 있어서:
//     · 꼭 가야 하는 메시지(reliable)는 '보낼 함(r)'에 번호를 붙여 넣어 두고, 받는 쪽이 '여기까지 받음(a)'을 알려 주면 그때 지워요.
//     · 자주 바뀌는 상태(unreliable: 위치·몬스터)는 'u'에 최신 것만 실어요 (놓쳐도 다음 것이 와요).
//   presence 는 한 사람 4KB까지라 그 안에 들어가게 잘라 보내요. 큰 메시지는 조각으로 나눠요.
// - 방 목록: db 의 lobby/<코드> 문서 (방장이 15초마다 시각을 새로 적어요. 40초 넘게 안 바뀌면 닫힌 방으로 봐요)
// - 우편함: db 의 mail 컬렉션(운영자가 보냄) + mailr/<내 id>(내가 받은 기록)
// - Claude 밖(내 컴퓨터 시험)에서는 BroadcastChannel·localStorage 로 흉내 내요 (같은 브라우저의 탭끼리).
// ======================================================================
window.abyssNet = (function () {
	'use strict';
	const Q = [];                       // 게임이 poll() 로 가져갈 일들
	const ev = (o) => Q.push(o);
	const hasClaude = !!(window.claude && typeof window.claude.use === 'function');
	// Claude 밖(GitHub Pages 등)에서는 Cloudflare 중계 서버로 모여요 (tools/relay). 주소 끝에 ?relay=주소 로 바꾸거나, ?local=1 이면 같은 브라우저 탭끼리 흉내
	const RELAY = (() => {
		let q = null;
		try { const s = new URLSearchParams(location.search); if (s.get('local')) return ''; q = s.get('relay'); } catch (e) { }
		if (q) return q.replace(/\/+$/, '');
		if (typeof window.ABYSS_RELAY === 'string') return window.ABYSS_RELAY;
		return 'https://abyss-relay.abyss-game.workers.dev';
	})();
	const RELAY_WS = RELAY.replace(/^http/, 'ws');
	// 아이디 저장(scripts/acct.gd)이 쓸 서버: 주소 끝에 ?relay= 로 남의 서버를 적은 링크로 비밀번호를 빼 가지 못하게, 우리 서버나 이 컴퓨터만 돼요
	window.abyssRelay = hasClaude ? '' : (/^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(RELAY) || RELAY === 'https://abyss-relay.abyss-game.workers.dev' ? RELAY : '');
	// 방 묶음: 게임이 판 이름(버전 · 테스트서버)을 알려 줘요. 묶음이 다르면 같은 방 코드라도 서로 안 만나요
	let NS = '';
	const nsq = () => (NS ? '?ns=' + encodeURIComponent(NS) : '');
	let rootRoom = null, db = null, user = null, me = null;
	const ready = (async () => {
		if (!hasClaude) { ev({ t: 'ready', room: true, db: false, local: !RELAY }); return; }
		try { [rootRoom, db, user] = await Promise.all([window.claude.use('room'), window.claude.use('db'), window.claude.use('user')]); } catch (e) { }
		try { if (user) me = await user.me(); } catch (e) { }
		ev({ t: 'ready', room: !!rootRoom, db: !!db, local: false, owner: !!(me && me.isOwner) });
	})();

	// ------------------------------------------------------------ 연결 (presence 로 주고받기)
	const LIMIT = 3900, CHUNK = 2600, HARD = 7600;   // HARD: 위치 소식이 커도 꼭 가야 하는 것 하나는 늘 실어요
	let R = null, myId = 0, myName = '', joined = '';
	let seq = 0, outbox = [], unrel = [], uc = 0, flushT = 0;
	// 상태(채널 1 이상: 내 위치·몬스터 위치)는 채널마다 가장 새 것 하나만, 묶음에 가장 먼저 실어요 (효과 그림에 밀려 빠지지 않게)
	let state = {};
	let last = {}, lastU = {}, ackOf = {}, seenPr = {}, known = new Set(), part = {};
	// 창이 가려진(알트탭) 사람: 브라우저가 게임을 멈춰도 여기 타이머는 1초에 한 번쯤 돌아서 '받았어요' 답은 계속 보내요.
	// 그래도 STALL 동안 답이 없으면 그 사람은 기다리지 않아요 (다른 사람이 렉 걸리지 않게)
	const STALL = 30000;   // 맵 만드는 동안(몇 초) 멈춘 사람도 기다려 줘요   // 가려진 창도 1초에 한 번쯤은 답해요. 5초 넘게 없으면 얼어붙은 것으로 봐요
	let ackAt = {}, bgT = 0;
	// 이어 보내기: 답을 기다리지 않고 sent 다음 것을 계속 실어 보내요. 답(ack)이 RTO 동안 안 늘면 안 받은 데부터 다시 보내요
	const RTO = 900;
	// 연결이 끊겨도 바로 나간 걸로 보지 않아요 (scripts/relay_net.gd 와 같은 약속): 내 연결이 끊기면 KEEP 동안 스스로 다시 붙고,
	// 남들도 그 사람을 KEEP 동안 기다려 줘요. h = 방장인지 · x = 일부러 나감 · k = 내가 이미 나간 걸로 친 사람들
	const KEEP = 25000, RETRY = 1500;
	let isHost = false, goneAt = {}, dropped = {}, hostOf = {};
	let sent = 0, progAt = 0, lastMin = -1;
	let dirty = false;
	// 렉 측정기 (게임 화면 구석): 1초마다 새로 세요
	const M = { pres: 0, presFail: 0, bytes: 0, rew: 0, sentAt: {}, rtt: {}, hz: {}, cnt: {}, t0: Date.now(), out: null };

	function reset() {
		sent = 0; progAt = 0; lastMin = -1;
		seq = 0; outbox = []; unrel = []; state = {}; uc = 0; last = {}; lastU = {}; ackOf = {}; seenPr = {}; known = new Set(); part = {}; ackAt = {};
		goneAt = {}; dropped = {}; hostOf = {};
	}

	// 내 컴퓨터 시험용 방: 같은 브라우저 탭끼리 BroadcastChannel
	function localRoom(name) {
		const bc = new BroadcastChannel('abyss-' + name);
		const label = Math.random().toString(36).slice(2);
		const others = {};   // label → {presence, at}
		let mine = {}, snap = Object.freeze([]);
		const rebuild = () => {
			const now = Date.now();
			for (const k in others) if (now - others[k].at > 60000) delete others[k];   // 진짜 room 처럼: 창이 가려져도 바로 나간 걸로 보지 않아요
			snap = Object.freeze([{ peer: label, sameTab: true, isMe: true, presence: mine }].concat(Object.keys(others).map((k) => ({ peer: k, sameTab: false, isMe: false, presence: others[k].presence }))));
		};
		bc.onmessage = (m) => { const d = m.data; if (d && d.peer) { if (d.bye) delete others[d.peer]; else others[d.peer] = { presence: d.pr, at: Date.now() }; rebuild(); } };
		const beat = setInterval(() => { bc.postMessage({ peer: label, pr: mine }); rebuild(); }, 500);
		return {
			presence(p) { mine = Object.freeze(Object.assign({}, mine, p)); bc.postMessage({ peer: label, pr: mine }); rebuild(); return Promise.resolve(); },
			peers() { return snap; },
			leave() { clearInterval(beat); bc.postMessage({ peer: label, bye: 1 }); bc.close(); return Promise.resolve(); },
		};
	}

	// 중계 서버 방 (Cloudflare): 같은 방 코드의 사람들과 '내 상태 한 덩어리'를 주고받아요. Claude room 과 똑같이 presence · peers · leave 를 줘요
	function relayRoom(name) {
		return new Promise((resolve, reject) => {
			let ws;
			const others = {};
			let mine = {}, snap = Object.freeze([]), done = false, ok = false, left = false, beat = 0, sentAt = 0, downAt = 0, redialT = 0, openT = 0;
			const rebuild = () => { snap = Object.freeze(Object.keys(others).map((k) => ({ peer: k, sameTab: false, isMe: false, presence: others[k] }))); };
			const sendMine = () => { if (ws.readyState === 1) { try { ws.send(JSON.stringify(mine)); sentAt = Date.now(); } catch (e) { } } };
			const api = {
				presence(p) { mine = Object.freeze(Object.assign({}, mine, p)); sendMine(); return Promise.resolve(); },
				peers() { return snap; },
				down() { return downAt > 0; },
				leave() { left = true; clearInterval(beat); clearTimeout(redialT); clearTimeout(openT); try { ws.close(1000); } catch (e) { } return Promise.resolve(); },
			};
			const fail = (c) => { if (done) return; done = true; clearTimeout(to); try { ws.close(); } catch (e) { } reject({ code: c }); };
			const to = setTimeout(() => fail('timeout'), 8000);
			// 같은 사람이 새 표식으로 다시 붙었으면 옛 표식은 버려요 (늦게 끊기는 옛 연결이 남아 있을 수 있어요)
			const put = (f, p) => { if (!(f in others)) for (const k in others) if (others[k] && p && others[k].id === p.id) delete others[k]; others[f] = p; };
			// 들어가 있다가 끊김: KEEP 동안 스스로 다시 붙어요
			const redial = () => {
				if (left) return;
				if (!downAt) { downAt = Date.now(); ev({ t: 'down' }); }
				if (Date.now() - downAt > KEEP) { left = true; downAt = 0; clearInterval(beat); ev({ t: 'lost' }); return; }
				clearTimeout(redialT);
				redialT = setTimeout(dial, Date.now() - downAt < 300 ? 300 : RETRY);
			};
			function dial() {
				if (left) return;
				let w;
				try { w = new WebSocket(RELAY_WS + '/room/' + encodeURIComponent(name) + nsq()); } catch (e) { if (ok) redial(); else fail('connect'); return; }
				ws = w;
				let shut = false;
				const dead = () => { if (shut) return; shut = true; clearTimeout(openT); if (w !== ws) return; if (ok) redial(); else fail('connect'); };
				clearTimeout(openT);
				if (ok) openT = setTimeout(() => { try { w.close(); } catch (e) { } dead(); }, 5000);
				w.onmessage = (m) => {
					if (w !== ws) return;
					let d;
					try { d = JSON.parse(m.data); } catch (e) { return; }
					if (d.err) { if (ok) { try { w.close(); } catch (e) { } dead(); } else fail(d.err); return; }
					if (d.hello) {
						clearTimeout(openT);
						for (const k in others) delete others[k];   // 다시 붙었을 때: 표식이 모두 새로 와요
						for (const e of d.all || []) put(e[0], e[1]);
						rebuild();
						if (!done) { done = true; ok = true; clearTimeout(to); beat = setInterval(() => { if (Date.now() - sentAt > 1500) sendMine(); }, 1000); resolve(api); }
						else if (downAt) { downAt = 0; dirty = true; sendMine(); ev({ t: 'up' }); }
						return;
					}
					if (d.f) { if (d.bye) { const op = (others[d.f] || {}).presence; if (op && op.x && known.has(op.id)) goneAt[op.id] = 1; delete others[d.f]; } else put(d.f, d.p); rebuild(); }
				};
				w.onclose = dead;
			}
			dial();
		});
	}

	async function join(code, id, name) {
		await leave();
		await ready;
		reset();
		myId = id; myName = String(name).slice(0, 24); joined = code;
		let why = '';
		try {
			// room 이름은 소문자·숫자·- _ . 만 돼요 (대문자를 넣으면 거절돼요)
			R = hasClaude ? (rootRoom ? await rootRoom.join('abyss-' + String(code).toLowerCase()) : null) : (RELAY ? await relayRoom(code) : localRoom(code));
		} catch (e) { R = null; why = (e && (e.code || e.message)) || ''; }
		if (!R) {
			const m = !hasClaude ? (why === 'full' ? '방이 가득 찼습니다.' : '게임 서버에 연결하지 못했습니다 (' + (why || '연결') + '). 인터넷을 확인하고 잠시 뒤에 다시 해 주세요.')
				: !rootRoom ? '방 기능을 쓸 수 없습니다. Claude 에 로그인한 채로 아티팩트 페이지에서 열어 주세요.'
				: why === 'not_permitted' ? '이 계정은 방에 들어갈 권한이 없습니다. (아티팩트 주인에게 권한을 받아 주세요)'
				: why === 'limit_reached' ? '지금은 방을 더 열 수 없습니다. 잠시 뒤에 다시 해 주세요.'
				: '방에 들어가지 못했습니다' + (why ? ' (' + why + ')' : '') + '. 잠시 뒤에 다시 해 주세요.';
			ev({ t: 'joinfail', m }); return;
		}
		dirty = true;
		flushT = setInterval(flush, 50);
		bgT = setInterval(() => { if (document.hidden) { pump(); flush(); } }, 250);
		ev({ t: 'joined', code });
	}

	async function leave() {
		if (flushT) clearInterval(flushT);
		if (bgT) clearInterval(bgT);
		flushT = 0; bgT = 0;
		const r = R; R = null; joined = ''; isHost = false;
		if (r) { try { r.presence({ x: 1 }).catch(() => { }); } catch (e) { } try { await r.leave(); } catch (e) { } }   // x: 일부러 나가요 (남들이 기다리지 않게)
	}

	// 보낼 것 넣기: to 0 = 모두, reliable 이면 번호를 붙여 보낼 함에
	function send(to, rel, d, ch) {
		if (!R) return;
		if (!rel && ch > 0 && d.length < LIMIT - 600) {
			state[(to | 0) + ":" + ch] = [to | 0, d];
			dirty = true;
		} else if (rel) {
			for (let i = 0; i < d.length || i === 0; i += CHUNK) {
				const more = i + CHUNK < d.length ? 1 : 0;
				outbox.push([++seq, to | 0, d.slice(i, i + CHUNK), more]);
				if (!more) break;
			}
			if (outbox.length > 4000) outbox.splice(0, outbox.length - 4000);   // 아무도 받지 않으면 끝없이 쌓이지 않게
			dirty = true;
		} else if (d.length < CHUNK) {
			unrel.push([to | 0, d]);
			if (unrel.length > 24) unrel.shift();
			dirty = true;
		}
	}

	function flush() {
		if (!R || !dirty || (R.down && R.down())) return;
		dirty = false;
		const a = Object.keys(last).map((k) => [+k, last[k]]);
		const pr = { id: myId, n: myName, q: seq, a, f: outbox.length ? outbox[0][0] : seq + 1, h: isHost ? 1 : 0, k: Object.keys(dropped).map(Number) };
		let used = new TextEncoder().encode(JSON.stringify(pr)).length + 96;   // 한글 이름은 글자당 3바이트라 바이트로 재요
		const u = [];
		for (const k in state) { u.push(state[k]); used += state[k][1].length + 16; }   // 위치는 언제나 먼저
		state = {};
		const r = [];
		const now = Date.now();
		if (outbox.length && (sent < outbox[0][0] - 1 || (sent >= outbox[0][0] && now - progAt > RTO))) { if (sent >= outbox[0][0]) M.rew++; sent = outbox[0][0] - 1; progAt = now; }   // 되감기: 안 받은 것부터 다시
		for (const e of outbox) { if (e[0] <= sent) continue; const l = e[2].length + 32; if (used + l > LIMIT && (used + l > HARD || r.length)) break; r.push(e); used += l; }
		if (r.length) sent = r[r.length - 1][0];
		if (outbox.length && outbox[outbox.length - 1][0] > sent) dirty = true;   // 더 보낼 게 남았어요
		else if (outbox.length) dirty = true;   // 답이 올 때까지 같은 끝을 계속 알려요 (되감기 판단용)
		pr.r = r;
		if (unrel.length) {   // 효과 그림: 남은 자리에 새 것부터
			const fx = [];
			for (let i = unrel.length - 1; i >= 0; i--) { const l = unrel[i][1].length + 16; if (used + l > LIMIT) continue; fx.unshift(unrel[i]); used += l; }
			unrel = [];
			u.push(...fx);
		}
		if (u.length) pr.u = [++uc, u];
		M.pres++;
		if (r.length) M.sentAt[r[r.length - 1][0]] = now;
		try { M.bytes += JSON.stringify(pr).length; } catch (e) { }
		R.presence(pr).catch(() => { dirty = true; M.presFail++; });
	}

	function deliver(pid, d) { ev({ t: 'pkt', f: pid, d }); }

	function pump() {
		if (!R || (R.down && R.down())) return;
		const alive = new Set();
		for (const p of R.peers()) {
			if (p.sameTab) continue;
			const pr = p.presence || {};
			const pid = pr.id | 0;
			if (!pid || pid === myId) continue;
			if (pid in dropped) { if (!dropped[pid]) { dropped[pid] = true; dirty = true; } continue; }   // 이미 나간 걸로 친 사람: 새 번호로 다시 들어와야 해요
			if (pr.x) { if (known.has(pid)) goneAt[pid] = 1; continue; }   // 일부러 나갔어요: 기다리지 않아요
			if (Array.isArray(pr.k) && pr.k.includes(myId)) { const r = R; R = null; clearInterval(flushT); clearInterval(bgT); flushT = 0; bgT = 0; try { r.leave(); } catch (e) { } ev({ t: 'lost' }); return; }   // 저쪽은 나를 이미 나간 걸로 쳤어요
			alive.add(pid);
			delete goneAt[pid];
			if (known.has(pid) && (pr.h | 0) !== (hostOf[pid] | 0)) { hostOf[pid] = pr.h | 0; ev({ t: 'host', id: pid, h: hostOf[pid] }); }   // 방장이 바뀜
			if (seenPr[pid] === pr) continue;
			seenPr[pid] = pr;
			M.cnt[pid] = (M.cnt[pid] || 0) + 1;
			const r = Array.isArray(pr.r) ? pr.r : [];
			if (!known.has(pid)) {
				known.add(pid);
				ackAt[pid] = Date.now();
				last[pid] = pr.f ? (pr.f | 0) - 1 : (r.length ? (r[0][0] | 0) - 1 : (pr.q | 0));
				lastU[pid] = Array.isArray(pr.u) ? pr.u[0] : 0;
				hostOf[pid] = pr.h | 0;
				ev({ t: 'peer', id: pid, on: true, n: String(pr.n || '').slice(0, 24), h: hostOf[pid] });
			}
			for (const e of r) {
				const s = e[0] | 0;
				if (s <= last[pid]) continue;
				if (s > last[pid] + 1) break;   // 사이를 못 받았어요: 보낸 쪽이 되감아 다시 보내요
				last[pid] = s;
				dirty = true;   // '여기까지 받음'을 알려야 해요
				if (e[1] !== 0 && e[1] !== myId) { part[pid] = ''; continue; }
				part[pid] = (part[pid] || '') + e[2];
				if (!e[3]) { deliver(pid, part[pid]); part[pid] = ''; }
			}
			if ((pr.f | 0) > last[pid] + 1) { last[pid] = (pr.f | 0) - 1; part[pid] = ''; dirty = true; ev({ t: 'gap', f: pid }); }   // 보낸 쪽이 이미 지워 버렸어요: 진짜 놓침
			if (Array.isArray(pr.u) && pr.u[0] !== lastU[pid]) {
				lastU[pid] = pr.u[0];
				for (const e of pr.u[1] || []) if (e[0] === 0 || e[0] === myId) deliver(pid, e[1]);
			}
			for (const x of pr.a || []) if (x[0] === myId) { const v = x[1] | 0; if (v !== ackOf[pid]) { ackAt[pid] = Date.now(); if (M.sentAt[v]) M.rtt[pid] = Date.now() - M.sentAt[v]; } ackOf[pid] = v; }
		}
		for (const pid of [...known]) {
			if (alive.has(pid)) continue;
			if (!goneAt[pid]) { goneAt[pid] = Date.now(); ev({ t: 'away', id: pid }); }   // 바로 나간 걸로 보지 않고 다시 붙기를 기다려요
			if (goneAt[pid] !== 1) { if (Date.now() - goneAt[pid] < KEEP) continue; dropped[pid] = false; }
			known.delete(pid); delete goneAt[pid]; delete hostOf[pid];
			delete last[pid]; delete lastU[pid]; delete ackOf[pid]; delete seenPr[pid]; delete part[pid]; delete ackAt[pid];
			ev({ t: 'peer', id: pid, on: false });
		}
		// 모두가 받은 것은 보낼 함에서 지워요
		if (!known.size) { if (outbox.length) { outbox = []; dirty = true; } }
		else {
			let min = Infinity, stalled = 0;
			const now = Date.now();
			for (const pid of known) {
				if (!(pid in ackOf)) continue;
				if (ackOf[pid] >= seq) ackAt[pid] = now;   // 다 받은 상태 = 밀린 게 없어요 (밀리기 시작한 때부터 STALL 을 재요)
				if (ackOf[pid] < seq && now - (ackAt[pid] || 0) > STALL) { stalled++; continue; }   // 오래 답이 없는 사람은 기다리지 않아요
				min = Math.min(min, ackOf[pid]);
			}
			if (min === Infinity && stalled) min = seq;
			if (min !== Infinity && min !== lastMin) { lastMin = min; progAt = now; }
			if (min !== Infinity && outbox.length && outbox[0][0] <= min) { outbox = outbox.filter((e) => e[0] > min); dirty = true; }
		}
	}

	// ------------------------------------------------------------ 방 목록 (db: lobby/<코드>)
	let lobbyUnsub = null, lobbyLocalT = 0;
	function lobbyWatch(on) {
		if (lobbyUnsub) { lobbyUnsub(); lobbyUnsub = null; }
		if (lobbyLocalT) { clearInterval(lobbyLocalT); lobbyLocalT = 0; }
		if (!on) return;
		ready.then(() => {
			if (db) {
				lobbyUnsub = db.collection('lobby').onSnapshot((sn) => {
					ev({ t: 'lobby', list: sn.docs.map((d) => Object.assign({ code: d.id }, d.data() || {})), now: Date.now() });
				}, () => ev({ t: 'lobby', list: [], err: 1, now: Date.now() }));
			} else if (!hasClaude && RELAY) {   // 중계 서버의 방 목록 (보고 있을 때만 4초마다)
				const tick = () => fetch(RELAY + '/lobby' + nsq(), { cache: 'no-store' }).then((r) => r.json()).then((o) => ev({ t: 'lobby', list: Array.isArray(o.list) ? o.list : [], now: +o.now || Date.now() })).catch(() => ev({ t: 'lobby', list: [], err: 1, now: Date.now() }));
				tick();
				lobbyLocalT = setInterval(tick, 4000);
			} else if (!hasClaude) {
				const tick = () => { let o = {}; try { o = JSON.parse(localStorage.getItem('abyss-lobby') || '{}'); } catch (e) { } ev({ t: 'lobby', list: Object.keys(o).map((k) => Object.assign({ code: k }, o[k])), now: Date.now() }); };
				tick();
				lobbyLocalT = setInterval(tick, 2000);
			} else ev({ t: 'lobby', list: [], err: 1, now: Date.now() });
		});
	}
	function lobbySet(code, json) {
		let v = {};
		try { v = JSON.parse(json); } catch (e) { return; }
		v.t = Date.now();
		ready.then(() => {
			if (db) db.doc('lobby/' + code).set(v).catch(() => { });
			else if (!hasClaude && RELAY) fetch(RELAY + '/lobby/' + encodeURIComponent(code) + nsq(), { method: 'POST', body: JSON.stringify(v) }).catch(() => { });
			else if (!hasClaude) { try { const o = JSON.parse(localStorage.getItem('abyss-lobby') || '{}'); o[code] = v; localStorage.setItem('abyss-lobby', JSON.stringify(o)); } catch (e) { } }
		});
	}
	function lobbyClose(code) {
		ready.then(() => {
			if (db) db.doc('lobby/' + code).delete().catch(() => { });
			else if (!hasClaude && RELAY) fetch(RELAY + '/lobby/' + encodeURIComponent(code) + nsq(), { method: 'DELETE', keepalive: true }).catch(() => { });
			else if (!hasClaude) { try { const o = JSON.parse(localStorage.getItem('abyss-lobby') || '{}'); delete o[code]; localStorage.setItem('abyss-lobby', JSON.stringify(o)); } catch (e) { } }
		});
	}

	// ------------------------------------------------------------ 우편함 (db: mail, mailr/<id>)
	const MAIL = { list: [], claim: {}, codes: [], stat: {}, on: false };
	const lget = (k) => { try { return localStorage.getItem(k); } catch (e) { return null; } };
	const lset = (k, v) => { try { localStorage.setItem(k, v); } catch (e) { } };
	async function hash(t) {
		t = String(t || '').trim().toUpperCase();
		if (!t) return '';
		try { const b = await crypto.subtle.digest('SHA-256', new TextEncoder().encode('abyss-mail:' + t)); return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join(''); } catch (e) { return ''; }
	}
	const live = (m) => !(m.exp && Date.now() > m.exp) && !(m.at && Date.now() < m.at);
	function mine(m) {
		if (!m || typeof m !== 'object' || !live(m)) return false;
		if (m.to === '*') return true;
		if (m.to && me && m.to === me.id) return true;
		if (typeof m.nm === 'string' && m.nm.trim() && me) {
			const k = m.nm.trim().toLowerCase();
			if ((me.name && me.name.toLowerCase() === k) || (me.email && me.email.toLowerCase().split('@')[0] === k)) return true;
		}
		return typeof m.ch === 'string' && !!m.ch && MAIL.codes.includes(m.ch);
	}
	const num = (v) => Math.max(0, Math.min(1e6, +v || 0) | 0);
	function mailPush() {
		const box = MAIL.list.filter((d) => mine(d.m) && !(d.m.ch && MAIL.claim[d.id])).map((d) => ({
			id: d.id, title: String(d.m.title || '운영자 우편').slice(0, 60), body: String(d.m.body || '').slice(0, 400),
			b: num(d.m.badges), sh: num(d.m.shards), cs: num(d.m.cshards), t: +(d.m.at || d.m.t) || 0, exp: +d.m.exp || 0, got: MAIL.claim[d.id] || null,
		})).sort((x, y) => y.t - x.t);
		const out = { t: 'mail', box, owner: !!(me && me.isOwner) };
		if (out.owner) out.all = MAIL.list.map((d) => ({
			id: d.id, title: String(d.m.title || '').slice(0, 60), b: num(d.m.badges), sh: num(d.m.shards), cs: num(d.m.cshards), t: +d.m.t || 0, exp: +d.m.exp || 0,
			to: d.m.to === '*' ? '전체' : d.m.nm ? '이름: ' + String(d.m.nm).slice(0, 40) : d.m.ch ? '쿠폰 코드' : '지정 계정', got: MAIL.stat[d.id] || 0,
		})).sort((x, y) => y.t - x.t);
		ev(out);
	}
	function mailInit() {
		if (MAIL.on) { mailPush(); return; }
		MAIL.on = true;
		try { const o = JSON.parse(lget('abyss-mailc') || '{}'); if (o && typeof o === 'object') MAIL.claim = o; } catch (e) { }
		try { const c = JSON.parse(lget('abyss-mailcode') || '[]'); if (Array.isArray(c)) MAIL.codes = c.slice(0, 20); } catch (e) { }
		ready.then(async () => {
			if (!db || !me || !me.id) { ev({ t: 'mailoff', m: hasClaude ? 'Claude 계정에 로그인해야 우편함을 쓸 수 있습니다.' : '우편함은 Claude 아티팩트에서만 열립니다.' }); MAIL.on = false; return; }
			try { const c = await db.doc('mailr/' + me.id).get(); if (c.exists) { const d = c.data() || {}; if (d.c && typeof d.c === 'object') for (const k in d.c) if (!MAIL.claim[k]) MAIL.claim[k] = d.c[k]; } } catch (e) { }
			lset('abyss-mailc', JSON.stringify(MAIL.claim));
			db.collection('mail').onSnapshot((sn) => { MAIL.list = sn.docs.map((d) => ({ id: d.id, m: d.data() || {} })); mailPush(); }, () => ev({ t: 'mailoff', m: '우편함을 불러오지 못했습니다.' }));
			if (me.isOwner) db.collection('mailr').onSnapshot((sn) => {
				const st = {};
				for (const d of sn.docs) { const c = (d.data() || {}).c || {}; for (const k in c) st[k] = (st[k] || 0) + 1; }
				MAIL.stat = st; mailPush();
			}, () => { });
		});
	}
	// 받기: 받을 수 있는 것만 기록하고, 게임에 보상을 알려 줘요 (게임이 슬롯에 넣어요)
	function mailClaim(idsJson, slot) {
		let ids = [];
		try { ids = JSON.parse(idsJson); } catch (e) { }
		const got = [];
		for (const id of ids) {
			const d = MAIL.list.find((x) => x.id === id);
			if (!d || !mine(d.m) || MAIL.claim[id]) continue;
			MAIL.claim[id] = { s: slot | 0, t: Date.now() };
			got.push({ id, b: num(d.m.badges), sh: num(d.m.shards), cs: num(d.m.cshards) });
		}
		lset('abyss-mailc', JSON.stringify(MAIL.claim));
		if (got.length && db && me && me.id) db.doc('mailr/' + me.id).set({ c: MAIL.claim }).catch(() => { });
		ev({ t: 'claimed', got });
		mailPush();
	}
	async function mailCode(text) {
		const h = await hash(text);
		const hit = h && MAIL.list.find((d) => d.m.ch === h && live(d.m));
		const used = h && MAIL.list.find((d) => d.m.ch === h && MAIL.claim[d.id]);
		if (used) { ev({ t: 'mailmsg', ok: false, m: '이미 사용한 쿠폰입니다.' }); return; }
		if (!hit) { ev({ t: 'mailmsg', ok: false, m: '올바르지 않거나 기한이 지난 쿠폰 코드입니다.' }); return; }
		if (!MAIL.codes.includes(h)) { MAIL.codes.push(h); lset('abyss-mailcode', JSON.stringify(MAIL.codes)); }
		ev({ t: 'mailmsg', ok: true, m: '쿠폰이 등록됐습니다. 우편을 확인하세요.' });
		mailPush();
	}
	// 운영자: 보내기 {title, body, b, sh, days, to:'*'|'nm'|'code', v}
	async function mailSend(json) {
		let o = {};
		try { o = JSON.parse(json); } catch (e) { }
		if (!db || !me || !me.isOwner) { ev({ t: 'mailmsg', ok: false, m: '운영자만 보낼 수 있습니다.' }); return; }
		const title = String(o.title || '').trim().slice(0, 60);
		if (!title) { ev({ t: 'mailmsg', ok: false, m: '제목을 입력하세요.' }); return; }
		const now = Date.now();
		const doc = { title, body: String(o.body || '').trim().slice(0, 400), badges: num(o.b), shards: num(o.sh), cshards: num(o.cs), t: now };
		if ((o.days | 0) > 0) doc.exp = now + (o.days | 0) * 864e5;
		const v = String(o.v || '').trim();
		if (o.to === 'nm') { if (!v) { ev({ t: 'mailmsg', ok: false, m: '받을 사람 이름을 입력하세요.' }); return; } doc.nm = v.slice(0, 40); }
		else if (o.to === 'code') { if (!v) { ev({ t: 'mailmsg', ok: false, m: '쿠폰 코드를 입력하세요.' }); return; } doc.ch = await hash(v); }
		else doc.to = '*';
		try { await db.collection('mail').add(doc); ev({ t: 'mailmsg', ok: true, m: '우편을 보냈습니다.', sent: true }); }
		catch (e) { ev({ t: 'mailmsg', ok: false, m: '보내기 실패: ' + ((e && e.code) || '오류') }); }
	}
	function mailDelete(id) {
		if (!db || !me || !me.isOwner) return;
		db.doc('mail/' + id).delete().then(() => ev({ t: 'mailmsg', ok: true, m: '우편을 회수했습니다.' })).catch(() => ev({ t: 'mailmsg', ok: false, m: '회수 실패' }));
	}

	// 렉 측정기: 1초 동안 센 것 (게임이 0.5초마다 물어봐요)
	function netStats() {
		const now = Date.now(), dt = (now - M.t0) / 1000;
		if (dt >= 1 || !M.out) {
			const peers = {};
			for (const pid of known) peers[pid] = { hz: Math.round((M.cnt[pid] || 0) / Math.max(dt, 0.001)), rtt: M.rtt[pid] | 0, behind: Math.max(0, seq - (ackOf[pid] | 0)) };
			M.out = { up: Math.round(M.pres / Math.max(dt, 0.001)), fail: M.presFail, kb: Math.round(M.bytes / Math.max(dt, 0.001) / 102.4) / 10, rew: M.rew, ob: outbox.length, peers };
			M.pres = 0; M.presFail = 0; M.bytes = 0; M.rew = 0; M.cnt = {}; M.t0 = now;
			for (const k in M.sentAt) if (+k <= seq - 3000) delete M.sentAt[k];
		}
		return JSON.stringify(M.out);
	}

	// 창을 닫거나 새로 고치면: 일부러 나가는 것으로 알려요 (방장이면 다른 사람이 바로 이어받게)
	if (window.addEventListener) window.addEventListener('pagehide', (e) => { if (!e.persisted) leave(); });

	return {
		setNs: (s) => { NS = String(s || '').toLowerCase().replace(/[^a-z0-9.\-]/g, '').slice(0, 24); },
		join: (code, id, name) => { join(String(code), id | 0, String(name)); },
		leave: () => { leave(); },
		setHost: (v) => { isHost = !!v; dirty = true; },
		send: (to, rel, d, ch) => send(to, !!rel, String(d), ch | 0),
		stats: () => netStats(),
		dbg: () => JSON.stringify({ ob: outbox.length, seq, ackOf, known: [...known], hidden: document.hidden, q: Q.length }),
		poll: () => { pump(); if (!Q.length) return ''; const s = JSON.stringify(Q); Q.length = 0; return s; },
		lobbyWatch: (on) => lobbyWatch(!!on), lobbySet: (c, j) => lobbySet(String(c), String(j)), lobbyClose: (c) => lobbyClose(String(c)),
		mailInit, mailClaim: (j, s) => mailClaim(String(j), s), mailCode: (t) => { mailCode(String(t)); }, mailSend: (j) => { mailSend(String(j)); }, mailDelete: (id) => mailDelete(String(id)),
	};
})();

// ======================================================================
// 전체화면 버튼 (왼쪽 위, 막 이름 창 아래 빈자리) (폰·태블릿처럼 손가락으로 누르는 화면에서만)
// 브라우저는 진짜 터치로 눌러야 전체화면을 허락해서, 게임 안이 아니라 페이지 위에 버튼을 띄워요.
// 전체화면을 쓸 수 없는 곳(아이폰 사파리, 허락이 없는 틀 안)에서는 버튼을 아예 안 보여요.
// ======================================================================
(function () {
	'use strict';
	const de = document.documentElement;
	const req = de.requestFullscreen || de.webkitRequestFullscreen;
	const can = (document.fullscreenEnabled || document.webkitFullscreenEnabled) && req;
	const touch = window.matchMedia && window.matchMedia('(pointer: coarse)').matches;
	if (!can || !touch) return;
	function isFull() { return !!(document.fullscreenElement || document.webkitFullscreenElement); }
	function make() {
		const b = document.createElement('button');
		b.textContent = '⛶ 전체화면';
		b.style.cssText = 'position:fixed;top:48px;left:8px;z-index:9999;padding:4px 10px;' +
			'font:600 12px sans-serif;color:#f2c14e;background:rgba(20,15,12,.85);border:1px solid #f2c14e;border-radius:8px;opacity:.9;transition:opacity .6s';
		b.addEventListener('click', function (ev) {
			ev.preventDefault();
			const p = req.call(de, { navigationUI: 'hide' });
			if (p && p.then) {
				p.then(function () {
					if (screen.orientation && screen.orientation.lock) screen.orientation.lock('landscape').catch(function () {});
				}).catch(function () { b.remove(); });   // 거절되면 다시는 안 보여요
			}
		});
		document.body.appendChild(b);
		setTimeout(function () { b.style.opacity = '.4'; }, 6000);   // 잠시 뒤 흐리게 (게임을 가리지 않게)
		const upd = function () { b.style.display = isFull() ? 'none' : ''; };
		// 막 이름 칸(게임 화면 기준 높이 83) 바로 아래: 화면이 큰 태블릿에서는 그만큼 더 내려요
		const put = function () { b.style.top = Math.max(48, Math.round(88 * Math.min(innerWidth / 1280, innerHeight / 720))) + 'px'; };
		put(); window.addEventListener('resize', put);
		document.addEventListener('fullscreenchange', upd);
		document.addEventListener('webkitfullscreenchange', upd);
	}
	if (document.body) make(); else window.addEventListener('DOMContentLoaded', make);
})();

// ======================================================================
// 키 넘겨주기: 게임(Godot)은 키를 게임 화면 칸(canvas)에서만 받아요.
// 일반 브라우저로 claude.ai 에서 열면, 클릭해도 그 칸으로 입력 위치가 안 옮겨져서 키가 사라질 때가 있어요.
// 그래서 키가 페이지 다른 곳으로 들어오면 잡아서 게임 화면 칸으로 넘겨주고, 클릭할 때마다 입력 위치를 게임 쪽으로 당겨요.
// (글 쓰는 칸·한글 조합 칸으로 가는 키는 건드리지 않아요)
// ======================================================================
(function () {
	'use strict';
	function cv() { return document.getElementById('canvas'); }
	function typing(t) {
		if (!t || t.nodeType !== 1) return false;
		const tag = t.tagName;
		return tag === 'INPUT' || tag === 'TEXTAREA' || t.isContentEditable || !!(t.closest && t.closest('.ime'));
	}
	function grab() {
		try { window.focus(); } catch (_) {}
		const c = cv();
		if (c && document.activeElement !== c && !typing(document.activeElement)) {
			try { c.focus({ preventScroll: true }); } catch (_) {}
		}
	}
	['keydown', 'keyup'].forEach(function (type) {
		window.addEventListener(type, function (ev) {
			if (ev.__abyss) return;
			const c = cv();
			if (!c || ev.target === c || typing(ev.target)) return;
			const e2 = new KeyboardEvent(type, {
				key: ev.key, code: ev.code, location: ev.location, repeat: ev.repeat,
				ctrlKey: ev.ctrlKey, shiftKey: ev.shiftKey, altKey: ev.altKey, metaKey: ev.metaKey,
				bubbles: true, cancelable: true,
			});
			e2.__abyss = true;
			c.dispatchEvent(e2);
			if (e2.defaultPrevented) ev.preventDefault();
			grab();
		}, true);
	});
	window.addEventListener('pointerdown', grab, true);
})();

// ======================================================================
// 글 쓰는 칸 (채팅): 게임 안 글칸 대신 브라우저의 진짜 글칸을 게임 위에 띄워요.
// - 한글 조합·띄어쓰기가 폰·전체화면에서도 그대로 돼요 (게임 글칸은 폰에서 띄어쓰기가 안 되고, 전체화면에서 한글이 안 됐어요)
// - 닫으면 글칸에서 손을 떼서 폰 자판도 바로 내려가요
// - 폰 '뒤로 가기': 게임에서 나가지 않고, 게임에 알려요 (채팅 닫기 · 일시정지)
// 게임(scripts/web.gd)이 abyssText.open/close 를 부르고, poll 로 Enter·Esc·뒤로 가기를 가져가요.
// ======================================================================
(function () {
	'use strict';
	// 칸 여러 개를 함께 띄울 수 있어요 (id 마다 하나: 대기실 채팅 · 방 이름 · 비밀번호 · 방 코드)
	const els = {};
	let cur = '', q = [];
	const IOS = /iPhone|iPad|iPod/.test(navigator.userAgent);
	function rect() {
		const c = document.getElementById('canvas');
		return c ? c.getBoundingClientRect() : { left: 0, top: 0, width: innerWidth, height: innerHeight };
	}
	function make(id) {
		if (els[id]) return els[id];
		const el = document.createElement('input');
		el.type = 'text';
		el.maxLength = 120;
		el.autocomplete = 'off';
		el.setAttribute('enterkeyhint', 'send');
		el.style.cssText = 'position:fixed;z-index:10000;display:none;box-sizing:border-box;margin:0;padding:0 8px;' +
			'font:16px sans-serif;color:#f2ede4;background:rgba(13,11,15,.94);border:1px solid rgba(153,204,255,.85);border-radius:4px;outline:none';
		el.addEventListener('focus', function () {
			cur = id;
			if (el._kind === 'name') try { el.setSelectionRange(0, el.value.length); } catch (_) {}   // 이름 칸: 바로 새로 쓰게
		});
		el.addEventListener('keydown', function (e) {
			e.stopPropagation();
			if (e.isComposing || e.keyCode === 229) return;   // 한글 조합 중인 Enter 는 글자 확정용
			if (e.key === 'Enter') {
				e.preventDefault();
				q.push({ k: 'send', id: id, v: el.value });
				if (el._keep) el.blur(); else el.value = '';   // 방 이름 같은 칸은 글자를 남겨요
			} else if (e.key === 'Escape') {
				e.preventDefault();
				q.push({ k: 'esc', id: id });
			}
		});
		// 글자가 바뀔 때마다 알려요 (같은 칸의 앞 소식은 덮어써요). 키를 뗄 때 · 칸을 떠날 때도 한 번 더
		function tell() {
			const last = q[q.length - 1];
			if (last && last.k === 'change' && last.id === id) last.v = el.value;
			else q.push({ k: 'change', id: id, v: el.value });
		}
		el.addEventListener('keyup', function (e) { e.stopPropagation(); tell(); });
		el.addEventListener('input', tell);
		el.addEventListener('change', tell);
		el.addEventListener('blur', tell);
		document.body.appendChild(el);
		els[id] = el;
		return el;
	}
	// 게임 속 칸 자리에 맞춰요. 화면이 작으면 칸 높이를 조금 키우되 가운데를 맞춰서 위아래 글씨를 덜 가려요
	function place(el, fx, fy, fw, fh) {
		const r = rect();
		const h = fh * r.height, H = Math.max(22, h);
		el.style.left = (r.left + fx * r.width) + 'px';
		el.style.top = (r.top + fy * r.height + (h - H) / 2) + 'px';
		el.style.width = Math.max(48, fw * r.width) + 'px';   // 옆 글씨·버튼을 가리지 않게 칸 너비 그대로
		el.style.height = H + 'px';
		el.style.fontSize = Math.round(Math.max(12, Math.min(16, H * 0.62))) + 'px';   // 작은 화면에서는 글씨도 작게
		if (IOS) el.style.fontSize = '16px';   // 아이폰은 16px 보다 작은 칸을 누르면 화면이 저절로 커져 버려요
		el.style.padding = H < 30 ? '0 4px' : '0 8px';
	}
	window.abyssText = {
		// 이미 같은 칸이 열려 있으면 자리만 옮겨요 (focus 는 처음 열 때만)
		// val 을 주면 그 글자로 채우고, Enter 를 눌러도 지우지 않아요 (방 이름 · 비밀번호 · 방 코드 칸)
		open: function (id, fx, fy, fw, fh, ph, focus, val, kind, maxl) {
			const el = make(id);
			if (kind && el._kind !== kind) {
				el._kind = kind;
				el.type = kind === 'pw' || kind === 'newpw' ? 'password' : 'text';
				el.autocomplete = { id: 'username', pw: 'current-password', newpw: 'new-password' }[kind] || 'off';
				el.autocapitalize = 'none'; el.spellcheck = false;
			}
			const again = el.style.display !== 'none';
			place(el, fx, fy, fw, fh);
			if (!again) {
				el.placeholder = ph || '';
				el._keep = typeof val === 'string';
				el.maxLength = el._keep ? (maxl || 20) : 120;
				el.value = el._keep ? val : '';
				el.style.display = 'block';
				if (focus) setTimeout(function () { try { el.focus({ preventScroll: true }); } catch (_) {} }, 0);
			}
		},
		close: function (id) {
			for (const k in els) {
				if (id && k !== id) continue;
				const el = els[k];
				if (el.style.display === 'none') continue;
				el.blur();
				el.value = '';
				el.style.display = 'none';
				if (cur === k) cur = '';
			}
		},
		// 지금 칸에 적힌 글자 (버튼을 누른 순간 바로 읽어요)
		get: function (id) {
			const el = els[id];
			return el && el.style.display !== 'none' ? el.value : null;
		},
		poll: function () {
			if (!q.length) return '';
			const s = JSON.stringify(q);
			q = [];
			return s;
		},
	};
	// 뒤로 가기: 페이지를 떠나지 않게 기록을 하나 더 쌓아 두고, 눌리면 게임에 알려요
	try {
		history.pushState({ abyss: 1 }, '');
		window.addEventListener('popstate', function () {
			history.pushState({ abyss: 1 }, '');
			q.push({ k: 'back', id: cur });
		});
	} catch (_) {}
})();

// ======================================================================
// 저장 보호 (scripts/meta.gd 가 window.abyssSave 를 불러요)
//
// 게임 저장(user://)은 브라우저 IndexedDB 에 들어가는데, 탭은 켤 때 한 번만 읽고 저장할 때는 통째로 덮어써요.
// 그래서 옛 탭을 건드리면 새 탭에서 모은 휘장이 옛날 수로 돌아갔어요.
// → 슬롯마다 번호가 붙은 사본을 localStorage 에 둬요. localStorage 는 탭끼리 바로 보여서, 게임이 더 새 저장을 알아볼 수 있어요.
// ======================================================================
window.abyssSave = (function () {
	'use strict';
	const K = 'abyss-godot-slot';
	const api = {
		read: (i) => { try { return localStorage.getItem(K + i) || ''; } catch (e) { return ''; } },
		write: (i, s) => { try { localStorage.setItem(K + i, s); return true; } catch (e) { return false; } },
		ok: () => { try { localStorage.setItem(K + '-t', '1'); localStorage.removeItem(K + '-t'); return true; } catch (e) { return false; } },
	};
	// 브라우저가 자리가 모자랄 때 저장을 지우지 않게 부탁해요 (파이어폭스는 허락 창이 떠서 빼요)
	try { if (navigator.storage && navigator.storage.persist && !/firefox/i.test(navigator.userAgent)) navigator.storage.persist().catch(() => { }); } catch (e) { }
	return api;
})();

// 게임 탭이 두 개 열려 있으면 두 탭 모두에 알려 줘요 (저장은 합쳐지니 막지는 않아요)
// 탭마다 잠금을 하나씩 쥐고 있고, 그 수를 세요. 탭이 닫히거나 꺼지면 브라우저가 알아서 풀어 줘요
(function () {
	'use strict';
	if (typeof BroadcastChannel !== 'function' || !navigator.locks || !navigator.locks.query) return;
	const NAME = 'abyss-godot-tab';
	let ch;
	try { ch = new BroadcastChannel(NAME); } catch (e) { return; }
	let bar = null, hidden = false, timer = 0;
	function show() {
		if (bar || hidden || !document.body) return;
		bar = document.createElement('div');
		bar.id = 'abyss-tabs';
		bar.style.cssText = 'position:fixed;left:50%;top:8px;transform:translateX(-50%);z-index:9000;display:flex;gap:12px;align-items:center;max-width:94vw;box-sizing:border-box;padding:8px 8px 8px 14px;background:#17120e;border:1px solid #8c6b38;border-radius:4px;color:#e6dfcf;font:14px/1.4 sans-serif;word-break:keep-all';
		const t = document.createElement('span');
		t.textContent = '게임이 다른 탭에도 열려 있습니다. 안 쓰는 탭은 닫아 주세요.';
		const x = document.createElement('button');
		x.textContent = '확인';
		x.style.cssText = 'flex:none;min-height:36px;padding:0 12px;background:#2a2016;border:1px solid #8c6b38;border-radius:4px;color:#f2c24f;font:bold 14px sans-serif;cursor:pointer';
		x.onclick = () => { hidden = true; hide(); };
		bar.append(t, x);
		document.body.appendChild(bar);
	}
	function hide() { if (bar) bar.remove(); bar = null; }
	async function check() {
		let n = 0;
		try { n = (await navigator.locks.query()).held.filter((l) => l.name === NAME).length; } catch (e) { }
		if (n > 1) {
			show();
			if (!timer) timer = setInterval(check, 3000);
		} else {
			hide(); hidden = false;
			clearInterval(timer); timer = 0;
		}
	}
	ch.onmessage = check;
	const start = () => navigator.locks.request(NAME, { mode: 'shared' }, () => { check(); ch.postMessage(1); return new Promise(() => { }); }).catch(() => { });
	if (document.body) start(); else window.addEventListener('DOMContentLoaded', start);
})();
