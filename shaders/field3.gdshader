shader_type canvas_item;
// 3·4·5막 바닥: 막마다 세 가지 땅(0 · 1 · 2)을 방과 통로마다 섞어서 그려요 (타일: tools/sprite/mk_tiles3.js, 고르는 값: world.gd FIELD_SKIN)
//   3막 0 무너진 용의 신전 · 1 흑요석 섬, 맵 밖은 용암 바다 / 4막 0 모래언덕 · 1 층진 붉은 협곡 · 2 갈라진 마른 땅 / 5막 0 얼어붙은 호수 · 1 얼음 덮인 돌 미궁 · 2 빙하 협곡
// 이 그림(Sprite2D)의 텍스처 = 바닥 마스크(1칸 = 8px), scale 8. 색 값은 0~255, 한 점은 2px
// 그림은 여섯 장까지만 (브라우저·휴대폰은 셰이더 하나가 16장까지인데 엔진이 여러 장을 먼저 써요)

uniform vec2 origin;                 // 마스크 (0,0) 칸의 Field 좌표
uniform vec2 px;                     // 맵 크기 (게임 px)
uniform sampler2D pre : filter_linear, repeat_disable;     // field_pre.gdshader
uniform sampler2D aux : filter_linear, repeat_disable;     // 위에서부터 0 벽 앞면에서 떨어진 거리 (10 = 8px) · 1 언덕 그늘 · 2 크레바스
uniform sampler2D soft : filter_linear, repeat_disable;    // 위에서부터 0 모래언덕 높이 (2px 눈금) · 1 밝기 (128 = 평지) · 2 땅 종류 (0~254 = 0~2) · 3 바닥에 가까운 정도
uniform vec2 soft_px;
uniform sampler2D t_all : filter_nearest, repeat_disable;
uniform sampler2D t_noise : filter_linear, repeat_enable;
uniform sampler2D lvl : filter_nearest, repeat_disable;    // 높은 지형 (field.gdshader 와 같은 그림)
uniform float has_lvl = 0.0;
uniform float has_soft = 0.0;        // 모래언덕이 있는 막

uniform vec3 rim0; uniform vec3 rim1; uniform vec3 rim2;   // 땅마다 모서리 빛깔
uniform vec3 jit = vec3(0.5);        // 땅마다 테두리가 울퉁불퉁한 정도
uniform vec3 dirt_at = vec3(0.66);   // 땅마다 재·모래·눈이 덮이는 정도 (작을수록 많아요, 2 = 없음)
uniform float amp = 1.4;             // 땅이 섞이는 정도 (큰 덩어리)
uniform float amp2 = 0.4;            // 땅이 섞이는 정도 (경계에 흩어진 조각)
uniform int last = 2;                // 마지막 땅 번호
uniform float grid = 0.0;            // 판석 크기 (점). 0 이면 판석 없이 자연스럽게 섞여요
uniform int slab = 0;                // 판석인 땅
uniform float over_k = 0.0;          // 겹치는 무늬 (3막 용암 금 · 4막 모래 물결)
uniform float lava = 0.0;
uniform float sea = 0.0;             // 1 = 벽 대신 땅과 맞닿은 용암 바다
uniform float hole = 0.0;            // 크레바스가 있는 막
uniform float cap = 0.0;             // 벽·절벽 위에 덮인 눈·모래 두께
uniform vec3 cap_c = vec3(210.0, 224.0, 240.0);
uniform float drift = 0.0;           // 벽 밑에 쌓인 눈·모래
uniform float lv_k = 0.12;           // 언덕이 한 층 높아질 때마다 밝아지는 정도
uniform float low = 1.0;             // 언덕이 있는 막의 맨 아래 땅 밝기 (위아래 땅이 같은 무늬여도 높이가 달라 보이게)
uniform vec3 cool = vec3(0.86, 0.84, 1.06);
uniform vec3 boss;                   // (cx, cy, R)
uniform float has_boss = 0.0;
uniform float wallh = 112.0;

varying vec2 lp;
void vertex() {
	if (sea > 0.5) VERTEX += (UV * 2.0 - 1.0) * 130.0;   // 3막: 맵 끝 너머도 용암 바다 (1040px)
	lp = VERTEX;
}

float stk(sampler2D t, float n, float all, vec2 uv) {
	float hh = float(textureSize(t, 0).y) / all;
	return texture(t, vec2(uv.x, (n * hh + clamp(uv.y * hh, 0.5, hh - 0.5)) / (all * hh))).r;
}
vec4 tl(vec2 q, vec2 s, vec2 at) { return texelFetch(t_all, ivec2(mod(floor(q), s) + at), 0); }
vec3 t_floor(int t, vec2 q) { return tl(q, vec2(512.0), t == 0 ? vec2(0.0) : t == 1 ? vec2(512.0, 0.0) : vec2(0.0, 512.0)).rgb; }
vec4 t_over(vec2 q) { return tl(q, vec2(512.0), vec2(512.0)); }
vec3 t_dirt(vec2 q) { return tl(q, vec2(256.0), vec2(0.0, 1024.0)).rgb; }
vec3 t_topf(int t, vec2 q) { return tl(q, vec2(256.0), vec2(256.0 + 256.0 * float(t), 1024.0)).rgb; }
vec3 t_top(int t, vec2 q) { return tl(q, vec2(256.0), vec2(t == 0 ? 0.0 : 256.0, 1280.0)).rgb; }
vec3 t_low(vec2 q) { return tl(q, vec2(256.0), vec2(512.0, 1280.0)).rgb; }
vec3 t_face(int t, vec2 q) { return tl(q, vec2(512.0, 96.0), t == 0 ? vec2(0.0, 1536.0) : t == 1 ? vec2(512.0, 1536.0) : vec2(0.0, 1632.0)).rgb; }
vec3 t_cliff(int t, vec2 q) { return tl(q, vec2(512.0, 96.0), t == 0 ? vec2(512.0, 1632.0) : t == 1 ? vec2(0.0, 1728.0) : vec2(512.0, 1728.0)).rgb; }
float pick(vec3 v, int t) { return t == 0 ? v.x : t == 1 ? v.y : v.z; }
vec3 rimc(int t) { return (t == 0 ? rim0 : t == 1 ? rim1 : rim2) / 255.0; }

float sh(vec2 p) { return stk(soft, 0.0, 4.0, (p - origin) / soft_px) * 510.0; }
float zone(vec2 p) { return stk(soft, 2.0, 4.0, (p - origin) / soft_px) * 255.0 / 127.0; }
ivec3 lt(vec2 p) { return ivec3(texture(lvl, (p - origin) / px).rgb * 255.0 + 0.5); }
int lk(vec2 p) { return lt(p).r & 7; }
bool up(int k) { return k == 1 || k == 4; }
bool under(vec2 p, int L) { int r = lt(p).r; return !up(r & 7) || (r >> 3) < L; }   // 여기보다 낮은 땅 (평지거나 아랫단)
// 그늘: 까맣게가 아니라 조금 푸르게 가라앉혀요
vec3 dusk(vec3 c, float s) { return c * (1.0 - s * vec3(1.0, 1.0, 0.86)); }
// 계단 밝기: 한 층 안에서 아래 칸은 어둡고 위 칸은 밝게
float rise(ivec3 lc) { return 0.72 + fract(float(lc.g) * 2.0 / 48.0 + 0.001) * 0.46 + min(float(lc.r >> 3), 5.0) * 0.1; }
int near3(float t) { return int(clamp(floor(t + 0.5), 0.0, float(last))); }

// 이 자리의 땅 종류. 판석이 있는 막은 판 하나가 통째로 같은 땅이에요
int kind(vec2 d, float bias) {
	if (grid > 0.5) d = (floor(d / grid) + 0.5) * grid;
	float n = (texture(t_noise, d / 256.0 * 0.29 + 0.21).r - 0.5) * amp + (texture(t_noise, d / 256.0 * 1.3 + 0.47).g - 0.5) * amp2;
	return near3(zone(d * 2.0) + n + bias);
}
// 재·모래·눈이 덮인 정도
float dn(vec2 d, float near) { return texture(t_noise, d / 256.0 * 0.31 + 0.13).r * 0.7 + texture(t_noise, d / 256.0).g * 0.3 + near * 0.2; }

vec3 ground(vec2 p, float near, float hh, out float glow, out int t) {
	vec2 d = floor(p / 2.0); glow = 0.0;
	float bias = -smoothstep(2.0, 24.0, hh) * 2.0;      // 모래언덕 위에는 모래만
	t = kind(d, bias);
	float f = 1.0;
	if (grid > 0.5) {   // 판석: 옆이 다른 땅이면 가장자리가 부서져 나가고, 판은 한 겹 올라와 있어요
		vec2 X = mod(d, grid);
		float ml = min(X.x, grid - 1.0 - X.x); float mt = min(X.y, grid - 1.0 - X.y); float m = min(ml, mt);
		if (m < 9.0) {
			vec2 dir = ml < mt ? vec2(X.x < 16.0 ? -1.0 : 1.0, 0.0) : vec2(0.0, X.y < 16.0 ? -1.0 : 1.0);
			int o = kind(d + dir * 12.0, bias);
			if (o != t && (o == slab || t == slab)) {
				float cut = texture(t_noise, d / 256.0 * 0.9 + 0.3).b * 13.0 - 3.0;
				if (t == slab) {
					if (m < cut) { t = o; if (cut - m < 2.5) f = dir.y + dir.x > 0.0 ? 0.55 : 0.8; }
					else if (m - cut < 1.6) f = dir.y + dir.x > 0.0 ? 0.72 : 1.24;
				} else if (m < 3.0 && dir.y + dir.x < 0.0) f = 0.6;
			}
		}
	} else {            // 자연스러운 땅: 모래가 바위를, 바위가 마른 땅을 덮어요
		if (kind(d - vec2(0.0, 2.0), bias) < t) f = 0.7;
		else if (kind(d + vec2(0.0, 2.0), bias) > t) f = 0.86;
	}
	float at = pick(dirt_at, t); vec3 c;
	float h = at < 1.5 ? dn(d, near) : 0.0;
	if (h > at) {
		c = t_dirt(d);
		if (dn(d + vec2(0.0, 2.0), near) < at) c *= 0.88; else if (dn(d - vec2(0.0, 2.0), near) < at) c *= 1.1;
	} else {
		c = t_floor(t, d) * f;
		if (h > at - 0.05 && dn(d - vec2(0.0, 2.0), near) > at) c *= 0.74;
		if (over_k > 0.0) {
			if (lava > 0.5) {
				if (t == 1) { vec4 o = t_over(d); glow = o.a * over_k; c = mix(c, o.rgb, glow); }
			} else if (t == 0) { vec4 o = t_over(d); c = mix(c, o.rgb, o.a * over_k * smoothstep(0.4, 0.5, texture(t_noise, d / 256.0 * 0.21 + 0.41).g)); }
		}
	}
	return c * (0.93 + texture(t_noise, d / 256.0 * 0.31 + 0.13).g * 0.16);
}

// 땅 바로 아래에 찰랑이는 용암: 땅과 함께 움직이고(떠 있는 섬처럼 보이지 않게), 제자리에서 일렁이며 천천히 흘러요
vec3 lava_sea(vec2 p, vec2 uv) {
	vec2 q = floor(p / 2.0);
	vec2 wv = (texture(t_noise, q / 256.0 * 0.45 + vec2(TIME * 0.011, -TIME * 0.007)).rg - 0.5) * 22.0;
	vec3 c = tl(floor(q + wv + vec2(TIME * 2.2, 0.0)), vec2(512.0), vec2(0.0, 512.0)).rgb;
	float near = stk(soft, 3.0, 4.0, uv);
	float beat = 0.86 + 0.30 * texture(t_noise, q / 256.0 * vec2(0.4, 0.7) + vec2(TIME * 0.008, 0.0)).r;
	return c * mix(0.46, 0.80, smoothstep(0.0, 0.42, near)) * beat;
}

void fragment() {
	vec2 p = floor((lp * 8.0 + origin) / 2.0) * 2.0 + 1.0;
	vec2 d = floor(p / 2.0);
	vec2 uv = (p - origin) / px;
	vec4 nz = texture(t_noise, d / 256.0 * 1.5);
	vec4 nw = texture(t_noise, d / 256.0 * 0.9 + 0.37);
	float z0 = zone(p);
	float jt = z0 < 1.0 ? mix(jit.x, jit.y, z0) : mix(jit.y, jit.z, z0 - 1.0);
	vec2 wp = (nw.gb - 0.5) * vec2(16.0, 14.0) * jt;             // 테두리: 판석 땅은 반듯하게, 바위 땅은 울퉁불퉁하게
	vec4 e = texture(pre, (p + wp - origin) / px);
	vec3 c; float glow = 0.0;
	float hm = hole > 0.5 ? stk(aux, 2.0, 3.0, (p + wp * 0.6 - origin) / px) : 0.0;
	if (hm > 0.5) {
		// ------------------------------------------------ 크레바스: 위쪽 가장자리 아래로 얼음 벽이 떨어지고 바닥은 어두워요
		float q = 44.0;
		for (int i = 1; i <= 11; i++) if (stk(aux, 2.0, 3.0, (p + wp * 0.6 - vec2(0.0, float(i) * 4.0) - origin) / px) < 0.5) { q = float(i) * 4.0; break; }
		int t = near3(z0);
		if (q < 5.0) c = cap_c / 255.0 * 0.95;
		else if (q < 44.0) c = t_cliff(t, vec2(d.x, q / 2.0 + 6.0)) * mix(0.95, 0.25, q / 44.0);
		else c = t_low(d) * (stk(aux, 2.0, 3.0, (p + wp * 0.6 + vec2(0.0, 7.0) - origin) / px) < 0.5 ? 1.5 : 0.7);
	} else if (e.r > 0.5) {
		// ------------------------------------------------ 바닥
		int k = 0; ivec3 lc = ivec3(0); vec2 w = p;
		if (has_lvl > 0.5) {
			k = lk(p);
			if (k != 3 && k != 5) {   // 계단은 반듯하게, 나머지는 테두리를 울퉁불퉁하게
				w = p + vec2(nw.g - 0.5, texture(t_noise, d / 256.0 * 0.75 + 0.11).g - 0.5) * vec2(18.0, 15.0) * jt;
				int k2 = lk(w);
				if (k2 == 3 || k2 == 5) w = p; else k = k2;
			}
			lc = lt(w);
		}
		int t = near3(z0);
		if (k == 0 || up(k)) {
			float hh = has_soft > 0.5 && k == 0 ? sh(p) : 0.0;
			if (k == 0) {
				vec2 gp = p;
				if (hh > 1.0) gp = floor((p + vec2(0.0, hh)) / 2.0) * 2.0 + 1.0;      // 땅 무늬가 비탈을 따라 늘어나고 줄어들어요
				c = ground(gp, e.a, hh, glow, t);
			} else {   // 언덕 위
				c = t_topf(t, d);
				float at = pick(dirt_at, t) + 0.04;
				if (at < 1.5) { float h = dn(d, 0.0); if (h > at) c = t_dirt(d) * (dn(d + vec2(0.0, 2.0), 0.0) < at ? 0.88 : 1.0); else if (h > at - 0.05 && dn(d - vec2(0.0, 2.0), 0.0) > at) c *= 0.76; }
				c *= 0.93 + texture(t_noise, d / 256.0 * 0.31 + 0.13).g * 0.16;
			}
			if (has_boss > 0.5 && sea > 0.5) {   // 3막 보스 방: 바닥에 깔린 커다란 마름모 문양
				vec2 q = abs(p - boss.xy); float m = q.x + q.y * 1.25; float R = boss.z * 0.86;
				if (m < R) {
					c = t_topf(0, d) * 0.96; glow = 0.0; t = 0;
					float b1 = R - m; float b2 = abs(m - R * 0.52);
					if (b1 < 5.0 || b2 < 3.0) c = vec3(0.60, 0.42, 0.23) * (0.8 + nz.g * 0.4);
					else if (b1 < 9.0 || (b2 < 7.0 && m < R * 0.52)) c *= 0.62;
				}
			}
			if (hh > 0.0 || has_soft > 0.5) {   // 모래언덕: 능선의 빛 드는 쪽과 그늘 쪽이 또렷하게 갈려요
				float li = stk(soft, 1.0, 4.0, (p - origin) / soft_px) * 2.0;
				if (k == 0) {
					if (li < 0.86) li = 0.86 - (0.86 - li) * 0.5;      // 그늘은 얼룩지지 않고 능선 따라 한 덩어리로
					float s = floor((li + (nz.g - 0.5) * 0.05 + (nw.b - 0.5) * 0.05) * 9.0 + 0.5) / 9.0;
					c *= mix(vec3(1.0), s < 1.0 ? cool : vec3(1.05, 1.0, 0.94), min(abs(s - 1.0) * 2.4, 1.0)) * mix(1.0, s, 1.15);
					if (hh > 14.0 && li > 0.92 && li < 1.12 && hh > sh(p - vec2(0.0, 10.0)) + 0.5 && hh > sh(p + vec2(0.0, 10.0)) - 0.6) c *= 1.13;
					c *= 1.0 + min(hh, 150.0) / 150.0 * 0.22;
					if (hh > 5.0) {   // 비탈을 따라 도는 모래 결: 어느 쪽이 높은지 보여요
						float q = fract((hh + (nw.g - 0.5) * 9.0) / 12.0);
						c *= q < 0.18 ? 0.92 : (q < 0.36 ? 1.06 : 1.0);
					}
				}
			}
			vec3 c0 = c;
			if (sea < 0.5) {
				c *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.42, e.b));      // 벽 밑 그림자
				c *= 1.0 - 0.42 * smoothstep(0.06, 0.55, e.a);            // 벽 가까운 구석
				if (drift > 0.5 && k == 0) {                              // 벽 밑에 쌓인 눈·모래
					float dh = (0.10 + nw.g * 0.24) * drift;
					if (e.b < dh) { c = t_dirt(d) * (e.b > dh - 0.03 ? 1.1 : 0.86); if (e.b < 0.05) c *= 0.8; } else if (e.b < dh + 0.04) c *= 0.75;
				}
				if (e.r < 0.6) c *= 0.7;                                   // 벽이 바닥에 닿는 선
			} else {
				if (e.r < 0.6) c = mix(c, rimc(t), 0.7); else if (e.r < 0.68) c *= 0.74;      // 땅 가장자리
				c += vec3(0.20, 0.065, 0.015) * smoothstep(0.05, 0.75, e.a);               // 바로 옆 용암이 비추는 빛
			}
			c = mix(c, c0, glow);
			if (up(k)) {   // 언덕 위: 높을수록 밝게 + 닳은 가장자리
				vec3 ed = cap > 0.0 ? cap_c / 255.0 : rimc(t);
				int L = lc.r >> 3;
				c *= 1.04 + min(float(L), 5.0) * lv_k;
				if (lk(w + vec2(0.0, 4.0)) == 2) c = ed * (1.04 + nz.g * 0.16);
				else if (cap <= 0.0 && lk(w + vec2(0.0, 7.0)) == 2) c *= 0.66;
				else if (under(w + vec2(-3.0, 0.0), L) || under(w + vec2(3.0, 0.0), L) || under(w + vec2(0.0, -3.0), L)) c *= 0.45;
				else if (under(w + vec2(-7.0, 0.0), L) || under(w + vec2(0.0, -7.0), L)) c = mix(c, ed, 0.6);
				else if (under(w + vec2(7.0, 0.0), L)) c = mix(c, ed, 0.3);
				if (k == 1) c = dusk(c, float(lc.b) / 255.0);              // 더 높은 덩어리의 그늘
			} else if (has_lvl > 0.5) c = dusk(c * mix(low, 1.0, glow), stk(aux, 1.0, 3.0, uv + (nw.gb - 0.5) * 7.0 / px) * mix(1.0, 0.3, glow));
			if (hole > 0.5 && hm > 0.2) c = mix(c, cap_c / 255.0, 0.55);
		} else if (k == 2) {
			// -------------------------------------------- 언덕 앞 절벽
			float u = float(lc.b) * 8.0 + mod(w.y - origin.y, 8.0);
			c = t_cliff(t, vec2(d.x + 131.0, u / 2.0)) * mix(1.2, 0.5, clamp(u / 112.0, 0.0, 1.0));   // 위는 빛, 아래로 갈수록 그늘
			float cu = cap * (0.55 + nz.g * 0.9);
			if (cap > 0.0) { if (u < cu) c = cap_c / 255.0 * (u > cu - 3.0 ? 0.82 : 1.02); else if (u < cu + 4.0) c *= 0.62; }
			else if (u < 7.0) c = max(c, vec3(0.2)) * 1.3; else if (u < 11.0) c *= 0.62;
			if (lk(w + vec2(0.0, 7.0)) != 2) c *= 0.5; else if (lk(w + vec2(0.0, 20.0)) != 2) c *= 0.74;      // 밑동
			int kl = lk(w + vec2(-5.0, 0.0)); int kr = lk(w + vec2(5.0, 0.0));
			if (kl != 2 && kl != 5 && kl != 3) c *= 1.14;                  // 왼쪽 모서리는 빛, 오른쪽은 그늘
			if (kr != 2 && kr != 5 && kr != 3) c *= 0.55;
		} else if (k == 3) {
			// -------------------------------------------- 계단: 16px 마다 한 칸
			float py = p.y - origin.y + (nw.g - 0.5) * 7.0 * jt; float st = floor(py / 16.0); float s = mod(py, 16.0);
			c = (sea > 0.5 && t == 0 ? mix(t_dirt(vec2(d.x + st * 61.0, d.y)), rimc(0), 0.42) : t_topf(t, vec2(d.x + st * 61.0, d.y))) * rise(lc);
			if (s >= 11.0) c *= 0.36; else if (s >= 8.0) c = max(c * 1.3, rimc(t) * 0.86 * rise(lc)); else if (s < 3.0) c *= 0.72;
			if (lk(p + vec2(-7.0, 0.0)) != 3) c *= 0.72;
		} else {
			// -------------------------------------------- 계단 옆 돌
			c = t_cliff(t, vec2(d.x, d.y + 40.0)) * 0.95;
			if (lk(p + vec2(-3.0, 0.0)) != 5) c *= 1.12; else if (lk(p + vec2(3.0, 0.0)) != 5) c *= 0.55;
		}
	} else {
		float k = e.g * 160.0;                                           // 아래쪽 바닥까지의 거리
		if (sea > 0.5) {
			// -------------------------------------------- 3막 맵 밖: 낮은 바위 턱 바로 아래에 용암이 닿아 있어요
			float q = e.b < 0.99 ? e.b * 192.0 : 999.0;                      // 위쪽 땅에서 내려온 거리
			float lip = 26.0 + (nw.g - 0.5) * 16.0;                          // 턱 높이
			float beat = sin(TIME * 1.3 + nw.b * 9.0 + p.x * 0.02) * 0.5 + 0.5;   // 가장자리가 찰랑이는 정도
			if (q < lip) {
				float u = q / lip;
				c = t_face(1, vec2(d.x, q / 2.0)) * mix(0.95, 0.62, u);
				c += vec3(0.55, 0.17, 0.03) * smoothstep(0.35, 1.0, u) * (0.75 + beat * 0.25);     // 달궈진 밑동
				if (q < 3.0) c *= 0.6;
			} else if (e.r > 0.30) {
				c = t_face(1, d) * 0.5 + vec3(0.26, 0.075, 0.015);      // 옆·위쪽 가장자리: 용암에 잠긴 바위
			} else {
				c = lava_sea(p, uv);
				float rim = max(q < 900.0 ? 1.0 - (q - lip) / 26.0 : 0.0, 1.0 - (0.30 - e.r) / 0.30 * 0.62 - (e.r < 0.004 ? 1.0 : 0.0));   // 1 = 바위에 닿은 자리
				rim = clamp(rim, 0.0, 1.0);
				float hot = 0.86 - beat * 0.13;
				if (rim > hot) c = vec3(1.0, 0.80, 0.42);                      // 바위에 닿아 하얗게 달궈진 선
				else if (rim > hot - 0.14) c = vec3(0.99, 0.55, 0.17);
				else c += vec3(0.42, 0.15, 0.03) * smoothstep(0.0, 0.8, max(rim, (1.0 - e.a) * 0.8));
			}
		} else if (k <= wallh) {
			// -------------------------------------------- 벽 앞면
			float r = wallh - k;                                          // 0 = 벽 위쪽
			float col = floor((d.x + floor(r / 24.0) * 5.0) / 16.0) * 32.0 + 16.0;
			int t = near3(zone(vec2(col, floor((p.y + k) / 64.0) * 64.0)) + (texture(t_noise, vec2(col * 0.0011, 0.43)).r - 0.5) * 1.2);
			c = t_face(t, vec2(d.x, r / 2.0));
			float kl = texture(pre, (p + wp - origin - vec2(10.0, 0.0)) / px).g; float kr = texture(pre, (p + wp - origin + vec2(10.0, 0.0)) / px).g;
			c *= mix(1.1, 0.62, r / wallh) * (1.0 + clamp((kr - kl) * 1.6, -0.24, 0.2));   // 휘어진 면마다 빛이 달라요
			float cr = cap * (0.7 + nz.g * 1.1 + nw.b * 0.5);
			if (cap > 0.0) { if (r < cr) c = cap_c / 255.0 * (r > cr - 3.0 ? 0.8 : 0.98); else if (r < cr + 5.0) c *= 0.58; }
			else if (r < 3.0) c = rimc(t) * 1.12; else if (r < 9.0) c *= 1.22; else if (r < 13.0) c *= 0.56;
			if (k < 6.0) c *= 0.55; else if (k < 20.0) c *= 0.8;
		} else {
			// -------------------------------------------- 벽 윗면 → 멀수록 어둠
			float dd = stk(aux, 0.0, 3.0, uv) * 204.0 + (nz.r - 0.5) * 16.0;
			c = t_top(near3(z0), d);
			c = mix(c * (cap > 0.0 ? 1.12 : 1.5), c * 0.85, smoothstep(6.0, 46.0, dd));
			c *= 1.0 - 0.95 * smoothstep(30.0, 170.0, dd);
			if (e.r > 0.37) c = (cap > 0.0 ? cap_c / 255.0 * 0.95 : rimc(near3(z0))) * (e.r > 0.45 ? 0.92 : 0.72);   // 바닥과 닿는 가장자리
			else if (e.r > 0.29) c *= 0.62;
		}
	}
	COLOR = vec4(max(c, 0.0), 1.0);
}
