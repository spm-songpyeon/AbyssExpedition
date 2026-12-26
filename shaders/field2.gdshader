shader_type canvas_item;
// 새 맵 바닥 (지금은 1막): 미리 그려 둔 타일 그림(tools/sprite/mk_tiles.js)과 밑그림(field_pre.gdshader)을 섞어요
// 이 그림(Sprite2D)의 텍스처 = 바닥 마스크(1칸 = 8px), scale 8. 색 값은 0~255, 한 점은 2px

uniform vec2 origin;                 // 마스크 (0,0) 칸의 Field 좌표
uniform vec2 px;                     // 맵 크기 (게임 px)
uniform sampler2D pre : filter_linear, repeat_disable;
// 크기가 같은 그림들을 위아래로 이어 붙인 한 장 (브라우저·휴대폰은 셰이더 하나가 그림을 16장까지만 쓸 수 있어요)
//   aux: 0 = 벽 앞면에서 떨어진 거리 (10 = 8px) · 1 = 언덕 그늘 · 2 = 크레바스 / soft: 0 = 높이 (2px 눈금) · 1 = 밝기 (128 = 평지)
uniform sampler2D aux : filter_linear, repeat_disable;
uniform sampler2D soft : filter_linear, repeat_disable;
float stk(sampler2D t, float n, float all, vec2 uv) {
	float hh = float(textureSize(t, 0).y) / all;
	return texture(t, vec2(uv.x, (n * hh + clamp(uv.y * hh, 0.5, hh - 0.5)) / (all * hh))).r;
}
uniform sampler2D t_all : filter_nearest, repeat_disable;   // 타일 여섯 장을 모은 그림 (mk_tiles.js pack)
uniform sampler2D t_noise : filter_linear, repeat_enable;
uniform vec3 rim; uniform vec3 moss;
uniform vec3 spk; uniform vec3 bspk;
uniform vec3 bfl1;                   // 보스방 바닥 빛깔
uniform vec3 boss;                   // (cx, cy, R)
uniform float boss_sq = 0.0;
uniform float has_boss = 0.0;
uniform float wallh = 112.0;
uniform float dirt_at = 0.56;        // 흙이 덮이는 정도 (작을수록 흙이 많아요)
uniform float has_lvl = 0.0;
uniform sampler2D lvl : filter_nearest, repeat_disable;    // 높은 지형 (field.gdshader 와 같은 그림)

// 부드러운 언덕 (scripts/hills.gd): 높이(2px 눈금)와 밝기(128 = 평지), 16px 칸
uniform float has_soft = 0.0;
uniform vec2 soft_px;

varying vec2 lp;

void vertex() { lp = VERTEX; }

float fh(float x, float y) {
	uint h = uint(int(x)) * 374761393u + uint(int(y)) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}
// 타일 한 점: q = 도트 자리 (끝없이 이어져요)
vec4 tl(vec2 q, vec2 size, vec2 at) { return texelFetch(t_all, ivec2(mod(floor(q), size) + at), 0); }
vec4 t_floor(vec2 q) { return tl(q, vec2(512.0), vec2(0.0)); }
vec4 t_fweb(vec2 q) { return tl(q, vec2(512.0), vec2(512.0, 0.0)); }
vec4 t_dirt(vec2 q) { return tl(q, vec2(256.0), vec2(0.0, 512.0)); }
vec4 t_top(vec2 q) { return tl(q, vec2(256.0), vec2(256.0, 512.0)); }
vec4 t_face(vec2 q) { return tl(q, vec2(512.0, 96.0), vec2(512.0, 512.0)); }
vec4 t_web(vec2 q) { return tl(q, vec2(512.0, 56.0), vec2(512.0, 608.0)); }
float sh(vec2 p) { return stk(soft, 0.0, 2.0, (p - origin) / soft_px) * 510.0; }
ivec3 lt(vec2 p) { return ivec3(texture(lvl, (p - origin) / px).rgb * 255.0 + 0.5); }
int lk(vec2 p) { return lt(p).r & 7; }
bool up(int k) { return k == 1 || k == 4; }
// 그늘: 까맣게가 아니라 조금 푸르게 가라앉혀요
vec3 dusk(vec3 c, float s) { return c * (1.0 - s * vec3(1.0, 1.0, 0.86)); }
// 계단 밝기: 한 층 안에서 아래 칸은 어둡고 위 칸은 밝게
float rise(ivec3 lc) { return 0.72 + fract(float(lc.g) * 2.0 / 48.0 + 0.001) * 0.46 + min(float(lc.r >> 3), 5.0) * 0.1; }

vec3 ground(vec2 p, float near) {   // near = 벽에 가까운 정도 (흙이 모여요)
	vec2 d = p / 2.0;
	vec4 a = texture(t_noise, d / 256.0 * 0.31 + 0.13);
	vec4 b = texture(t_noise, d / 256.0);
	float h = a.r * 0.62 + b.g * 0.26 + b.a * 0.12 + near * 0.16;
	vec3 c;
	if (h > dirt_at + 0.018) c = t_dirt(d).rgb;
	else {
		c = t_floor(d).rgb;
		if (h > dirt_at) c *= 0.84;                               // 흙이 바위를 덮기 시작하는 테두리
	}
	float g = texture(t_noise, d / 256.0 * 0.23 + 0.57).r + (b.b - 0.5) * 0.22;
	if (g > 0.6) {                                                 // 이끼: 어두운 틈부터 스며요
		float l = dot(c, vec3(0.33));
		c = mix(c, moss / 255.0 * (l * 4.0), min(0.6, (g - 0.6) * 5.0) * (1.0 - smoothstep(0.2, 0.34, l) * 0.5));
	}
	c *= 0.92 + a.g * 0.18;
	float wb = t_fweb(d + vec2(159.0, 87.0)).a;     // 바닥에 깔린 거미줄: 벽 쪽일수록 많고 진하게
	float wn = texture(t_noise, d / 256.0 * 0.19 + 0.71).g + near * 0.3;
	return mix(c, vec3(0.78, 0.77, 0.76), wb * smoothstep(0.44, 0.62, wn) * 0.62);
}

void fragment() {
	vec2 p = floor((lp * 8.0 + origin) / 2.0) * 2.0 + 1.0;
	vec2 d = p / 2.0;
	vec4 nz = texture(t_noise, d / 256.0 * 1.5);
	vec4 nw = texture(t_noise, d / 256.0 * 0.9 + 0.37);
	vec2 wp = (nw.gb - 0.5) * vec2(16.0, 14.0);                    // 테두리를 바위처럼 조금 울퉁불퉁하게
	vec4 e = texture(pre, (p + wp - origin) / px);
	vec3 c;
	if (e.r > 0.5) {
		// ------------------------------------------------ 바닥
		int k = 0; ivec3 lc = ivec3(0); vec2 w = p;
		if (has_lvl > 0.5) {
			k = lk(p);
			if (k != 3 && k != 5) {   // 계단은 반듯하게, 나머지는 테두리를 울퉁불퉁하게
				w = p + vec2(nw.g - 0.5, texture(t_noise, d / 256.0 * 0.75 + 0.11).g - 0.5) * vec2(18.0, 15.0);
				int k2 = lk(w);
				if (k2 == 3 || k2 == 5) w = p; else k = k2;
			}
			lc = lt(w);
		}
		if (k == 0 || up(k)) {
			float hh = has_soft > 0.5 ? sh(p) : 0.0;
			vec2 gp = p;
			if (hh > 1.0) gp = floor((p + vec2(0.0, hh)) / 2.0) * 2.0 + 1.0;   // 땅 무늬가 비탈을 따라 늘어나고 줄어들어요
			c = ground(gp, k == 0 ? e.a : 0.0);
			if (has_soft > 0.5) {
				float li = stk(soft, 1.0, 2.0, (p - origin) / soft_px) * 2.0;
				float jit = (nz.g - 0.5) * 0.10 + (nw.b - 0.5) * 0.06;
				li = floor((li + jit) * 11.0 + 0.5) / 11.0;                    // 도트 그림처럼 몇 단계로 끊어서
				if (hh > 6.0) {
					float hn = hh + (nw.g - 0.5) * 26.0 + (nz.b - 0.5) * 7.0;
					float a0 = floor(hn / 26.0);
					float h1 = sh(p + vec2(0.0, 4.0)) - hh; float h2 = sh(p + vec2(0.0, 8.0)) - hh;
					float brk = texture(t_noise, d / 256.0 * 0.6 + 0.63).r;
					float fr = fract(hn / 26.0);                               // 층마다 턱 쪽은 밝고 안쪽은 어둡게 → 한 겹씩 올라가 보여요
					float steep = clamp((sh(p + vec2(0.0, -10.0)) - sh(p + vec2(0.0, 10.0))) / 9.0, 0.0, 1.0);
					li *= 1.0 + (0.16 - fr * 0.3) * steep;
					if (brk > 0.3) {   // 층진 바위 턱: 아래로 꺾이는 줄은 어둡게, 바로 위는 빛
						if (floor((hn + h1) / 26.0) < a0) li *= 0.4;
						else if (floor((hn + h2) / 26.0) < a0) li *= 1.6;
					}
					c *= 1.0 + min(hh, 170.0) / 170.0 * 0.95;      // 높이 올라갈수록 밝게
				}
				c *= li;
			}
			if (has_boss > 0.5) {
				vec2 q = p - boss.xy;
				float r = boss_sq > 0.5 ? max(abs(q.x), abs(q.y)) : length(q);
				float in_b = 1.0 - smoothstep(boss.z * 0.86, boss.z * 1.02, r + (nz.r - 0.5) * 60.0);
				c = mix(c, dot(c, vec3(0.36)) * bfl1 / 255.0 * 3.4, in_b * 0.72);
				if (fh(d.x, d.y) < 0.0004) c = mix(spk, bspk, in_b) / 255.0;
			} else if (fh(d.x, d.y) < 0.0004) c = spk / 255.0;
			c *= 1.0 - 0.52 * (1.0 - smoothstep(0.0, 0.42, e.b));     // 벽 밑 그림자
			c *= 1.0 - 0.46 * smoothstep(0.06, 0.55, e.a);            // 벽 가까운 구석
			if (e.r < 0.6) c *= 0.7;                                   // 벽이 바닥에 닿는 선
			if (up(k)) {   // 언덕 위: 높을수록 밝게 + 닳은 가장자리
				c *= 1.04 + min(float(lc.r >> 3), 5.0) * 0.13;
				if (lk(w + vec2(0.0, 4.0)) == 2) c = rim / 255.0 * (1.02 + nz.g * 0.2);
				else if (lk(w + vec2(0.0, 7.0)) == 2) c *= 0.66;
				else if (!up(lk(w + vec2(-3.0, 0.0))) || !up(lk(w + vec2(3.0, 0.0))) || !up(lk(w + vec2(0.0, -3.0)))) c *= 0.4;
				else if (!up(lk(w + vec2(-7.0, 0.0))) || !up(lk(w + vec2(0.0, -7.0)))) c = mix(c, rim / 255.0, 0.62);
				else if (!up(lk(w + vec2(7.0, 0.0)))) c = mix(c, rim / 255.0, 0.3);
				if (k == 1) c = dusk(c, float(lc.b) / 255.0);          // 더 높은 덩어리의 그늘
			} else if (has_lvl > 0.5) c = dusk(c, stk(aux, 1.0, 3.0, (p - origin + (nw.gb - 0.5) * 7.0) / px));
		} else if (k == 2) {
			// -------------------------------------------- 언덕 앞 절벽
			float u = float(lc.b) * 8.0 + mod(w.y - origin.y, 8.0);
			c = t_face(vec2(d.x + 131.0, d.y)).rgb;
			c *= mix(1.2, 0.48, clamp(u / 112.0, 0.0, 1.0));           // 위는 빛, 아래로 갈수록 그늘
			if (u < 7.0) c = max(c, vec3(0.2)) * 1.35;
			else if (u < 11.0) c *= 0.6;
			int kb = lk(w + vec2(0.0, 7.0));
			if (kb != 2) c *= 0.55;                                    // 밑동
			else if (lk(w + vec2(0.0, 18.0)) != 2) c *= 0.8;
			int kl = lk(w + vec2(-5.0, 0.0)); int kr = lk(w + vec2(5.0, 0.0));
			if (kl != 2 && kl != 5 && kl != 3) c *= 1.14;              // 왼쪽 모서리는 빛, 오른쪽은 그늘
			if (kr != 2 && kr != 5 && kr != 3) c *= 0.52;
			else if (kr == 2 && lk(w + vec2(16.0, 0.0)) != 2 && lk(w + vec2(16.0, 0.0)) != 5) c *= 0.78;
		} else if (k == 3) {
			// -------------------------------------------- 바위 층계: 16px 마다 한 칸
			float py = p.y - origin.y + (texture(t_noise, vec2(d.x * 1.1, d.y * 0.5) / 256.0).g - 0.5) * 9.0;   // 사람이 깎은 계단이 아니라 층진 바위처럼
			float st = floor(py / 16.0);
			float s = mod(py, 16.0);
			c = t_floor(vec2(d.x + st * 61.0, d.y)).rgb * rise(lc) * (0.94 + fh(st, 9.0) * 0.12);
			if (s >= 11.0) c *= 0.36;                                  // 앞면
			else if (s >= 8.0) c = max(c * 1.35, rim / 255.0 * 0.86 * rise(lc));    // 앞턱에 닿는 빛
			else if (s < 3.0) c *= 0.7;                               // 윗칸 그늘
			if (lk(p + vec2(-7.0, 0.0)) != 3) c *= 0.7;                // 옆 돌 그늘
		} else {
			// -------------------------------------------- 계단 옆 돌
			c = t_face(vec2(d.x, d.y + 40.0)).rgb * 0.95;
			if (lk(p + vec2(-3.0, 0.0)) != 5) c *= 1.12; else if (lk(p + vec2(3.0, 0.0)) != 5) c *= 0.55;
		}
	} else {
		// ------------------------------------------------ 벽
		float k = e.g * 160.0;
		if (k <= wallh) {
			float r = wallh - k;                                       // 0 = 벽 위쪽
			c = t_face(d).rgb;
			float kl = texture(pre, (p + wp - origin - vec2(10.0, 0.0)) / px).g; float kr = texture(pre, (p + wp - origin + vec2(10.0, 0.0)) / px).g;
			c *= mix(1.1, 0.6, r / wallh) * (1.0 + clamp((kr - kl) * 1.6, -0.24, 0.2));   // 휘어진 면마다 빛이 달라요
			float lip = 8.0 + nz.g * 9.0;
			if (r < 2.5) c = rim / 255.0 * 1.12;
			else if (r < lip) c = max(c * 1.35, rim / 255.0 * 0.62);
			else if (r < lip + 4.0) c *= 0.5;
			float wb = t_web(vec2(d.x, clamp(r / 2.0, 0.5, 55.5))).a;
			if (r > 3.0 && r < 111.0 && texture(t_noise, vec2(d.x / 256.0 * 0.2, 0.4)).r > 0.34) c = mix(c, vec3(0.8, 0.8, 0.78), wb * 0.7);
			if (k < 6.0) c *= 0.55;
			else if (k < 20.0) c *= 0.8;
		} else {
			// -------------------------------------------- 벽 윗면 → 멀수록 어둠
			float dn = stk(aux, 0.0, 3.0, (p - origin) / px) * 204.0 + (nz.r - 0.5) * 16.0;
			c = t_top(d).rgb;
			c = mix(c * 1.55, c * 0.9, smoothstep(6.0, 46.0, dn));
			c *= 1.0 - 0.95 * smoothstep(30.0, 170.0, dn);
			if (e.r > 0.37) c = rim / 255.0 * (e.r > 0.45 ? 0.92 : 0.7);   // 바닥과 닿는 가장자리
			else if (e.r > 0.29) c *= 0.55;
		}
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
