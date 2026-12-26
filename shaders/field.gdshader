shader_type canvas_item;
// 웹판 fChunk 한 점 색(field.gd color_at)을 그래픽카드에서 그려요.
// 이 그림(Sprite2D)의 텍스처 = 바닥 마스크(1칸 = 8px, 흰색 = 걸을 수 있는 바닥), scale 8 로 깔아요.
// 웹판과 같은 2px 도트. 색 값은 0~255.

uniform vec2 origin;                 // 마스크 (0,0) 칸의 Field 좌표 (x0, y0)
uniform vec3 fl0; uniform vec3 fl1;  // 바닥 두 색
uniform vec3 face0; uniform vec3 face1;
uniform vec3 top; uniform vec3 rim;
uniform vec3 moss; uniform vec3 soil; uniform float has_moss = 0.0;
uniform float cob = 0.0;             // 자갈 벽 크기 (0 = 벽돌)
uniform vec3 vein; uniform float has_vein = 0.0;
uniform vec3 spk; uniform float has_spk = 0.0;
uniform float tile = 0.0;            // 2막 판석
uniform float lava = 0.0;            // 3막
uniform float dune = 0.0;            // 4막
uniform float voidc = 0.0;           // 3막 허공
uniform float obs = 0.0;             // 3막: 흑요석 벽돌 바닥 (가끔 빛나는 이음매) · 허공으로 떨어지는 옆면에 불빛
uniform float sand = 0.0;            // 4막: 부드러운 모래 비탈 벽 · 모래 언덕 윗면 · 노을(주황)↔보라 빛
uniform float wallh = 64.0;          // 벽 앞면 높이(px). 크면 벽이 두꺼운 덩어리로 보여요
uniform float ceil_dark = 0.0;       // 1 = 벽 너머(천장)를 벽에서 멀수록 어둡게
// 크기가 같은 그림들을 위아래로 이어 붙인 한 장 (브라우저·휴대폰은 셰이더 하나가 그림을 16장까지만 쓸 수 있어요)
//   aux: 0 = 벽 앞면에서 떨어진 거리 (10 = 8px) · 1 = 언덕 그늘 · 2 = 크레바스 / soft: 0 = 높이 (2px 눈금) · 1 = 밝기 (128 = 평지)
uniform sampler2D aux : filter_linear, repeat_disable;
uniform sampler2D soft : filter_linear, repeat_disable;
float stk(sampler2D t, float n, float all, vec2 uv) {
	float hh = float(textureSize(t, 0).y) / all;
	return texture(t, vec2(uv.x, (n * hh + clamp(uv.y * hh, 0.5, hh - 0.5)) / (all * hh))).r;
}
uniform float ice = 0.0;             // 5막: 얼음 벽돌 벽 · 눈 덮인 윗면 · 조용한 바닥 · 크레바스
// 보스방 바닥 (1막 보랏빛)
uniform float has_bfl = 0.0;
uniform vec3 bfl0; uniform vec3 bfl1; uniform vec3 bspk;
uniform vec3 boss;                   // (cx, cy, R)
uniform float boss_sq = 0.0;
// 막 특징 (4차 시안)
uniform float sig_ash = 0.0;         // 1막: 재가 내려앉은 밝은 점
uniform float sig_web = 0.0;         // 1막: 벽 앞면에 늘어진 거미줄 커튼
uniform float sig_arch = 0.0;        // 2막: 벽 앞면 아치 창 (168px마다, 창 가운데 x%168 = 80)
uniform vec4 carpet = vec4(0.0);     // 2막: 보스 방 융단 (x0, y0, x1, y1), 0이면 없음
uniform float carpet_v = 0.0;        // 1 = 세로로 깔린 융단
uniform vec3 acc0; uniform vec3 acc1; // 융단 빨강, 금장

uniform sampler2D pre : filter_linear, repeat_disable;   // 매끈한 벽 테두리 밑그림 (field_pre.gdshader)
uniform vec2 map_px;                 // 맵 크기 (게임 px)
// 부드러운 언덕 (4막, scripts/hills.gd): 높이(2px 눈금)와 밝기(128 = 평지), 16px 칸
uniform float has_soft = 0.0;
uniform vec2 soft_px;
float soft_h(vec2 uv) { return stk(soft, 0.0, 2.0, uv); }
float soft_l(vec2 uv) { return stk(soft, 1.0, 2.0, uv); }


varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

float fh(float x, float y) {
	uint h = uint(int(x)) * 374761393u + uint(int(y)) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}

float fvn(float x, float y, float s) {
	x /= s; y /= s;
	float xi = floor(x); float yi = floor(y);
	float xf = x - xi; float yf = y - yi;
	float u = xf * xf * (3.0 - 2.0 * xf);
	float v = yf * yf * (3.0 - 2.0 * yf);
	float p = fh(xi, yi); float q = fh(xi + 1.0, yi);
	float r = fh(xi, yi + 1.0); float t = fh(xi + 1.0, yi + 1.0);
	return p + (q - p) * u + (r - p) * v + (p - q - r + t) * u * v;
}

vec3 fcob(float x, float y, float sz) {
	float ix = floor(x / sz); float iy = floor(y / sz);
	float f1 = 1e9; float f2 = 1e9; float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			float cx = ix + float(i); float cy = iy + float(j);
			float px = (cx + 0.2 + fh(cx, cy) * 0.6) * sz;
			float py = (cy + 0.2 + fh(cy, cx + 7.0) * 0.6) * sz;
			float d = length(vec2(x - px, y - py));
			if (d < f1) { f2 = f1; f1 = d; id = fh(cx * 3.0, cy * 5.0); }
			else if (d < f2) { f2 = d; }
		}
	}
	return vec3(f2 - f1, id, f1 / sz);
}

uniform sampler2D mask : filter_nearest;
bool at(int i, int j) {
	ivec2 s = textureSize(mask, 0);
	if (i < 0 || j < 0 || i >= s.x || j >= s.y) return false;
	return texelFetch(mask, ivec2(i, j), 0).r > 0.75;
}
// 구멍 칸 (마스크 128): 5막 크레바스
bool hole(int i, int j) {
	ivec2 s = textureSize(mask, 0);
	if (i < 0 || j < 0 || i >= s.x || j >= s.y) return false;
	float v = texelFetch(mask, ivec2(i, j), 0).r;
	return v > 0.3 && v < 0.75;
}

float hv(vec2 p) {
	float n = fvn(p.x, p.y, 34.0) - 0.5;                       // 테두리를 크게 구불거리게 (±8px)
	vec2 uv = (p + vec2(n, -n * 0.8) * 16.0 - origin) / map_px;
	return stk(aux, 2.0, 3.0, uv) + (fh(floor(p.x / 4.0), floor(p.y / 4.0)) - 0.5) * 0.3;
}
bool vhole(vec2 p) { return hv(p) > 0.5; }

// 높은 지형 (scripts/height.gd): R = 종류 (1 위 · 2 절벽 · 3 계단 · 4 가장자리 · 5 계단 옆) + 층 × 8, G = 높이 (2px 눈금), B = 절벽 줄 번호 / 바닥 그늘
uniform float has_lvl = 0.0;
uniform sampler2D lvl : filter_nearest;
ivec3 lt(ivec2 q) {
	ivec2 s = textureSize(lvl, 0);
	if (q.x < 0 || q.y < 0 || q.x >= s.x || q.y >= s.y) return ivec3(0);
	return ivec3(texelFetch(lvl, q, 0).rgb * 255.0 + 0.5);
}
int lk(int i, int j) { return lt(ivec2(i, j)).r & 7; }
ivec2 lcell(vec2 p) {   // 이 점이 속한 칸. 돌·흙 절벽은 테두리를 조금 울퉁불퉁하게 (계단과 벽돌은 반듯하게)
	ivec2 g = ivec2(floor((p - origin) / 8.0));
	if (tile > 0.5) return g;
	if (obs > 0.5) {   // 3막: 비스듬한 테두리를 곧은 선으로 (네 칸을 섞어 더 많은 쪽으로)
		vec2 q = (p - origin) / 8.0 - 0.5;
		ivec2 b = ivec2(floor(q)); vec2 r = q - vec2(b);
		int k0 = lk(b.x, b.y); int k1 = lk(b.x + 1, b.y); int k2 = lk(b.x, b.y + 1); int k3 = lk(b.x + 1, b.y + 1);
		if (k0 == k1 && k0 == k2 && k0 == k3) return g;
		float w0 = (1.0 - r.x) * (1.0 - r.y); float w1 = r.x * (1.0 - r.y); float w2 = (1.0 - r.x) * r.y; float w3 = r.x * r.y;
		float s0 = w0 + (k1 == k0 ? w1 : 0.0) + (k2 == k0 ? w2 : 0.0) + (k3 == k0 ? w3 : 0.0);
		float s1 = w1 + (k0 == k1 ? w0 : 0.0) + (k2 == k1 ? w2 : 0.0) + (k3 == k1 ? w3 : 0.0);
		float s2 = w2 + (k0 == k2 ? w0 : 0.0) + (k1 == k2 ? w1 : 0.0) + (k3 == k2 ? w3 : 0.0);
		float s3 = w3 + (k0 == k3 ? w0 : 0.0) + (k1 == k3 ? w1 : 0.0) + (k2 == k3 ? w2 : 0.0);
		float m = max(max(s0, s1), max(s2, s3));
		if (s0 == m) return b;
		if (s1 == m) return b + ivec2(1, 0);
		if (s2 == m) return b + ivec2(0, 1);
		return b + ivec2(1, 1);
	}
	int k = lk(g.x, g.y);
	if (k == 3 || k == 5) return g;
	if (k == lk(g.x - 1, g.y) && k == lk(g.x + 1, g.y) && k == lk(g.x, g.y - 1) && k == lk(g.x, g.y + 1)) return g;   // 테두리가 아니면 바로
	vec2 w = p + (vec2(fvn(p.x, p.y, 11.0), fvn(p.x + 57.0, p.y + 91.0, 13.0)) - 0.5) * vec2(9.0, 7.0);
	ivec2 g2 = ivec2(floor((w - origin) / 8.0));
	int k2 = lk(g2.x, g2.y);
	return (k2 == 3 || k2 == 5) ? g : g2;
}
int lkp(vec2 p) { ivec2 g = lcell(p); return lk(g.x, g.y); }

// 절벽 돌 무늬: x = 이음매까지 거리, y = 돌마다 다른 값, z = 가운데에서 먼 정도
vec3 stone(float x, float y, float sz) {
	if (obs > 0.5) {   // 3막: 세로로 쪼개진 검은 돌기둥
		float sx = x + (fvn(x, y, 90.0) - 0.5) * 10.0;
		float col = floor(sx / 16.0);
		float cut = mod(y + fh(col, 7.0) * 60.0, 58.0);
		return vec3(min(mod(sx, 16.0), cut < 2.0 ? 1.0 : 9.0), fh(col, floor((y + fh(col, 7.0) * 60.0) / 58.0)), abs(mod(sx, 16.0) - 6.0) / 10.0);
	}
	if (tile > 0.5) {   // 2막: 벽돌
		float row = floor(y / 16.0);
		float bx = x + mod(row, 2.0) * 16.0;
		float mx = mod(bx, 32.0); float my = mod(y, 16.0);
		return vec3(min(min(mx, 32.0 - mx), min(my, 16.0 - my)) + 0.6, fh(floor(bx / 32.0), row), 0.4);
	}
	if (sand > 0.5) {   // 4막: 가로로 쌓인 모래 바위 띠
		float w = y + (fvn(x, y, 60.0) - 0.5) * 14.0;
		return vec3(mod(w, 14.0) < 2.0 ? 1.0 : 5.0, fh(floor(w / 14.0), 3.0), 0.3);
	}
	if (ice > 0.5) {   // 5막: 세로로 갈라진 얼음
		float col = floor((x + fvn(x, y, 40.0) * 8.0) / 10.0);
		return vec3(mod(x + fvn(x, y, 40.0) * 8.0, 10.0) < 2.0 ? 1.6 : 6.0, fh(col, 41.0), 0.2);
	}
	return fcob(x, y, sz);
}

void fragment() {
	vec2 fp = floor((lp * 8.0 + origin) / 2.0) * 2.0;     // 2px 도트
	float x = fp.x; float y = fp.y;
	int i = int(floor((x - origin.x) / 8.0));
	int j = int(floor((y - origin.y) / 8.0));
	vec3 c = vec3(0.0);
	vec2 wq = vec2(0.0);                                   // 돌·얼음 벽은 테두리를 조금 울퉁불퉁하게 (벽돌과 모래는 반듯하게)
	if (tile < 0.5 && sand < 0.5) wq = (vec2(fvn(x, y, 13.0), fvn(x + 57.0, y + 91.0, 15.0)) - 0.5) * vec2(11.0, 9.0);
	vec4 e = texture(pre, (fp + 1.0 + wq - origin) / map_px);
	bool isF = e.r > 0.5;
	bool isH = false;
	if (ice > 0.5 && isF) {   // 크레바스 테두리: 칸 계단 대신 매끈하고 울퉁불퉁한 선
		isH = vhole(vec2(x, y));
		isF = !isH;
	}
	if (isF) {
		float y0 = y;
		float hh = has_soft > 0.5 ? soft_h((fp + 1.0 - origin) / soft_px) * 510.0 : 0.0;
		if (hh > 1.0) y = floor((y + hh) / 2.0) * 2.0;     // 모래 무늬가 비탈을 따라 늘어나고 줄어들어요
		float t = fvn(x, y, 46.0);
		bool in_b = false;
		if (has_bfl > 0.5) {
			if (boss_sq > 0.5) in_b = max(abs(x - boss.x), abs(y - boss.y)) < boss.z;
			else in_b = length(vec2(x - boss.x, y - boss.y)) < boss.z * (0.9 + 0.1 * fvn(x, y, 50.0));
		}
		c = in_b ? mix(bfl0, bfl1, t) : mix(fl0, fl1, t);
		if (obs > 0.5) {   // 흑요석 벽돌: 14px 줄, 28px 벽돌, 줄마다 반 칸 밀림
			float row = floor(y / 14.0);
			float sx = x + mod(row, 2.0) * 14.0;
			float bid = fh(floor(sx / 28.0), row);
			c *= 0.9 + bid * 0.2;
			if (mod(y, 14.0) < 2.0 || mod(sx, 28.0) < 2.0) {
				c = fl0 * 0.55;
				if (fh(floor(sx / 28.0) + 17.0, row) < 0.06) c = vec3(255.0, 106.0, 30.0) * 0.8;   // 빛나는 이음매
			} else if (mod(y, 14.0) < 4.0) c *= 1.18;   // 벽돌 윗면 빛
		}
		if (tile > 0.5) {
			float tx = floor(x / 32.0); float ty = floor(y / 32.0);
			if (fh(tx + 31.0, ty * 7.0 + 5.0) < 0.025 || (fvn(x, y, 260.0) < 0.18 && fh(tx, ty + 9.0) < 0.35)) {
				float nn = fh(floor(x / 4.0), floor(y / 4.0));
				c = vec3(50.0 + nn * 10.0, 46.0 + nn * 8.0, 44.0 + nn * 6.0);   // 빠진 판석: 어두운 흙
			}
		}
		if (has_moss > 0.5) {
			float mn = fvn(x + 3000.0, y, 150.0) + (fvn(x, y, 40.0) - 0.5) * 0.35;
			if (mn > 0.6) c = mix(c, moss, min(0.75, (mn - 0.6) * 4.0));
			float sn = fvn(x, y + 4000.0, 190.0);
			if (sn < 0.24) c = mix(c, soil, min(0.5, (0.24 - sn) * 4.0));
		}
		float hn = fh(floor(x / 4.0), floor(y / 4.0));
		if (hn < 0.05) c *= 0.9; else if (hn > 0.975) c *= 1.08;
		if (tile > 0.5) {
			float txm = mod(x, 32.0); float tym = mod(y, 32.0);
			if (txm < 2.0 || tym < 2.0) c *= vec3(0.8, 0.8, 0.83);
			else c *= 1.0 + (fh(floor(x / 32.0), floor(y / 32.0)) * 0.22 - 0.11) * 0.45;
		}
		float cr = abs(fvn(x, y, tile > 0.5 ? 60.0 : (lava > 0.5 ? 58.0 : 34.0)) - 0.5);
		if (lava > 0.5 && fvn(x + 311.0, y, 140.0) < 0.42) cr += 1.0;
		if (dune > 0.5) cr += 1.0;
		if (lava < 0.5 && fvn(x + 77.0, y, 160.0) < (tile > 0.5 ? 0.75 : 0.55)) cr += 1.0;
		if (cr < 0.018) {
			if (lava > 0.5) {
				float p = 1.0 - cr / 0.018;
				c = vec3(c.r + (255.0 - c.r) * p, c.g + (110.0 - c.g) * p * 0.9, c.b * (1.0 - p) + 30.0 * p);
			} else c *= ice > 0.5 ? 0.9 : 0.55;   // 5막은 금을 옅게 (바닥은 조용히)
		}
		if (dune > 0.5) {
			float w = sin(y * 0.09 + fvn(x, y, 80.0) * 9.0);
			if (w > 0.85) c *= vec3(1.07, 1.07, 1.05); else if (w < -0.8) c *= 0.9;
		}
		if (sig_ash > 0.5) {
			float a = fh(floor(x / 2.0) + 77.0, floor(y / 2.0) + 13.0);
			if (a > 0.988) c = vec3(132.0, 127.0, 121.0);
			else if (a > 0.975) c = mix(c, vec3(110.0, 106.0, 101.0), 0.6);
		}
		if (has_spk > 0.5 && fh(floor(x / 2.0), floor(y / 2.0)) < 0.0015) c = in_b ? bspk : spk;
		if (carpet.z > carpet.x && x >= carpet.x && x < carpet.z && y >= carpet.y && y < carpet.w) {
			float across = carpet_v > 0.5 ? min(x - carpet.x, carpet.z - 2.0 - x) : min(y - carpet.y, carpet.w - 2.0 - y);
			float along = carpet_v > 0.5 ? min(y - carpet.y, carpet.w - y) : min(x - carpet.x, carpet.z - x);
			float tear = fvn(x, y, 16.0) - (along < 40.0 ? (40.0 - along) / 160.0 : 0.0);
			if (tear >= 0.28 && (across >= 6.0 || tear >= 0.36)) {
				vec3 cc = acc0;
				if (across < 4.0) cc = acc1;
				else if (across < 8.0) cc = acc0 * 0.7;
				else if (mod(x - y, 24.0) < 2.0) cc = acc0 * 0.85;
				if (tear < 0.33) cc *= 0.65;
				c = cc * (0.9 + fh(floor(x / 4.0), floor(y / 4.0)) * 0.15);
			}
		}
		y = y0;
		if (has_soft > 0.5) {   // 모래 능선: 몇 단계로 끊은 빛 + 비탈을 따라 흐르는 바람 결
			float li = soft_l((fp + 1.0 - origin) / soft_px) * 2.0;
			li = floor((li + (fvn(x, y, 18.0) - 0.5) * 0.05) * 14.0 + 0.5) / 14.0;
			if (hh > 5.0) {
				float hn2 = hh + (fvn(x, y, 60.0) - 0.5) * 16.0;
				float r2 = mod(hn2, 13.0);
				if (r2 < 1.6) li *= 0.93; else if (r2 < 3.4) li *= 1.05;
				c *= 1.0 + min(hh, 150.0) / 150.0 * 0.12;
				vec2 q0 = fp + 1.0 - origin;
				float h2 = hh * 2.0;
				float cv = max(h2 - (soft_h((q0 + vec2(0.0, 13.0)) / soft_px) + soft_h((q0 - vec2(0.0, 13.0)) / soft_px)) * 510.0,
					h2 - (soft_h((q0 + vec2(13.0, 0.0)) / soft_px) + soft_h((q0 - vec2(13.0, 0.0)) / soft_px)) * 510.0);
				li += 0.24 * smoothstep(3.0, 14.0, cv);                                    // 능선 꼭대기에 걸린 빛
			}
			c *= mix(vec3(0.86, 0.84, 1.08), vec3(1.0), clamp(li, 0.0, 1.0));   // 그늘은 보랏빛으로
			c *= li;
		}
		c *= 1.0 - (voidc > 0.5 ? 0.0 : 0.46) * (1.0 - smoothstep(0.0, 0.34, e.b));   // 벽 밑 그림자
		c *= 1.0 - (voidc > 0.5 ? 0.24 : 0.34) * smoothstep(0.06, 0.55, e.a);         // 벽 가까운 구석
		if (e.r < 0.6) c *= 0.72;                                                      // 벽이 바닥에 닿는 선
		if (has_lvl > 0.5) {
			ivec2 g = lcell(vec2(x, y));
			ivec3 lc = lt(g);
			int k = lc.r & 7;
			float fl = float(lc.r >> 3);                     // 몇 층인지
			float nz = fh(floor(x / 4.0), floor(y / 4.0));
			if (k == 1) {   // 위: 높을수록 밝게, 가장자리는 닳아서 더 밝게
				if (tile > 0.5) {   // 2막: 건물 안이었던 자리 = 바둑판 돌바닥 + 닳은 띠
					vec2 q = floor(vec2(x, y) / 24.0); vec2 m = mod(vec2(x, y), 24.0);
					float r = fh(q.x + 5.0, q.y + 71.0);
					c = mod(q.x + q.y, 2.0) < 0.5 ? vec3(104.0, 92.0, 86.0) : vec3(70.0, 62.0, 68.0);
					c *= 0.9 + r * 0.18;
					if (m.x < 2.0 || m.y < 2.0) c *= 0.7; else if (m.x < 4.0 || m.y < 4.0) c *= 1.08;
					if (r < 0.1 || fvn(x, y, 90.0) < 0.2) c = mix(vec3(54.0, 48.0, 44.0), c, 0.25) * (0.9 + nz * 0.2);   // 깨져 나간 자리
					if (nz > 0.96) c *= 0.85;
				} else if (obs > 0.5) {   // 3막: 마름모 판석
					vec2 q = vec2(x + y * 1.5, x - y * 1.5) / 36.0; vec2 m = fract(q) * 36.0;
					c = fl1 * (1.0 + fh(floor(q.x) + 3.0, floor(q.y) + 9.0) * 0.3);
					if (m.x < 2.6 || m.y < 2.6) c = fh(floor(q.x), floor(q.y)) < 0.1 ? vec3(255.0, 106.0, 30.0) * 0.7 : fl0 * 0.6;
				}
				c *= 1.06 + min(fl, 5.0) * (ice > 0.5 ? 0.03 : 0.12);   // 5막 눈은 원래 밝아서 조금만
				if (lkp(vec2(x, y + 6.0)) == 2) c = mix(c, rim, 0.62);
				else if (lkp(vec2(x, y + 12.0)) == 2) c = mix(c, rim, 0.25);
				else if (lkp(vec2(x, y - 6.0)) == 4) c *= 0.8;
				c *= 1.0 - stk(aux, 1.0, 3.0, (fp + 1.0 - origin) / map_px) * vec3(1.0, 1.0, 0.86);   // 더 높은 덩어리의 그늘
			} else if (k == 4) {   // 옆·뒤 가장자리 돌
				vec3 cb = stone(x, y, 11.0);
				c = mix(rim, face0, 0.35) * (0.82 + cb.y * 0.4) * (0.94 + min(fl, 5.0) * 0.05);
				if (cb.x < 1.8) c *= 0.5;
				if (lkp(vec2(x, y - 4.0)) != 4) c = rim * 1.12;
				int kl = lkp(vec2(x - 3.0, y)); int kr = lkp(vec2(x + 3.0, y));
				if ((kl != 4 && kl != 1) || (kr != 4 && kr != 1)) c *= 0.55;
			} else if (k == 2) {   // 남쪽 절벽 면
				float u = lk(i, j) == 2 ? float(lt(ivec2(i, j)).b) * 8.0 + mod(y - origin.y, 8.0) : float(lc.b) * 8.0 + mod(y - origin.y, 8.0);
				float f = clamp(u / 52.0, 0.0, 1.0);
				float deep = clamp((u - 40.0) / 160.0, 0.0, 1.0);
				vec3 cb = stone(x, y, 14.0);
				c = mix(face0 * 1.05, face1, 0.12 + f * 0.45 + deep * 0.4) * (0.72 + cb.y * 0.5 - cb.z * 0.2) * mix(1.14, 0.62, clamp(u / 112.0, 0.0, 1.0));
				if (cb.x < 2.2) c *= ice > 0.5 ? 0.78 : (sand > 0.5 ? 0.72 : 0.42);
				if (obs > 0.5) {   // 3막: 왼쪽 면은 빛, 오른쪽 면은 그늘. 밑동 틈으로 용암 빛
					float sd = float(lt(ivec2(g.x - 1, g.y)).b) - float(lt(ivec2(g.x + 1, g.y)).b);
					if (lk(g.x - 1, g.y) == 2 && lk(g.x + 1, g.y) == 2) c *= sd > 0.5 ? 1.28 : (sd < -0.5 ? 0.66 : 1.0);
					if (lkp(vec2(x, y + 16.0)) != 2 && cb.x < 2.4 && cb.y < 0.5) c = mix(c, vec3(255.0, 106.0, 30.0), 0.7);
				}
				if (ice > 0.5) {   // 5막: 윗입술에서 늘어진 고드름
					float ic = mod(x, 12.0);
					float il = 8.0 + fh(floor(x / 12.0), 77.0) * 26.0;
					if (u < il * (1.0 - abs(ic - 6.0) / 5.0)) c = mix(rim, face0, clamp(u / il, 0.0, 1.0) * 0.55);
				}
				if (ice > 0.5 && cb.y > 0.8 && f < 0.8) c = mix(c, rim, 0.4);
				if (obs > 0.5 ? lkp(vec2(x, y - 5.0)) != 2 : u <= 5.0) c = rim * 1.15;
				else if (obs > 0.5 ? lkp(vec2(x, y - 9.0)) != 2 : (u <= 9.0 && ice < 0.5)) c *= 0.62;
				else if (mod(u, 48.0) < 3.0) c = mix(c, rim, 0.3);   // 층마다 옅은 띠 (몇 층인지 세어져요)
				if (lk(g.x, g.y + 1) != 2) c *= 0.6; else if (lk(g.x, g.y + 2) != 2) c *= 0.8;
			} else if (k == 3) {   // 계단: 12px 마다 한 칸 (밝은 디딤판 + 어두운 앞면)
				float s = mod(y - origin.y, 12.0);
				float st = floor((y - origin.y) / 12.0);
				float z = float(lc.g) * 2.0;
				c = mix(rim, face0, 0.45) * (0.62 + fract(z / 48.0 + 0.001) * 0.42 + min(fl, 5.0) * 0.1) * (0.92 + fh(floor(x / 18.0) + st * 3.0, st) * 0.18);
				if (s >= 8.0) c *= 0.36;
				else if (s < 2.0) c *= 1.22;
				else if (mod(x + fh(st, 5.0) * 40.0, 26.0) < 2.0) c *= 0.7;
				if (nz > 0.95) c *= 0.8;
				if (ice > 0.5) {   // 5막: 계단 대신 눈 비탈
					c = mix(face0, rim, 0.62 + min(z, 144.0) / 144.0 * 0.3) * (0.95 + fvn(x, y * 2.0, 22.0) * 0.1);
					if (mod(y + floor(sin(x * 0.12 + st) * 3.0), 16.0) < 2.0) c *= 0.93;
				}
			} else if (k == 5) {   // 계단 옆 돌
				c = mix(rim, face0, 0.2) * (0.9 + nz * 0.15);
				if (mod(y, 12.0) < 2.0) c *= 0.6;
			} else c *= 1.0 - stk(aux, 1.0, 3.0, (fp + 1.0 - origin) / map_px) * vec3(1.0, 1.0, 0.86);   // 아래 바닥 그늘 (field.gd _shade · hills.gd cast)
		}
	} else if (isH && ice > 0.5) {
		float u = 99.0;     // 위쪽 바닥까지 거리 → 떨어지는 면
		for (int q = 1; q <= 8; q++) {
			if (at(i, j - q)) { u = y - (origin.y + float(j - q + 1) * 8.0); break; }
		}
		if (ice > 0.5) {
			// 크레바스: 위쪽 가장자리에서 내려가는 얼음 절벽 → 그 아래 깊은 어둠 (가장자리에서 멀수록 더 깊게)
			// 가장자리까지 거리: 2px씩 걸어가며 매끈한 테두리 기준으로 재요
			float dS = 99.0; float dW = 99.0; float dE = 99.0;
			u = 99.0;
			// 가까운 곳은 2px, 먼 곳은 6px씩 (계산 줄이기)
			float st = 2.0;
			float dd = 0.0;
			for (int q = 0; q < 24; q++) { dd += st; if (!vhole(vec2(x, y - dd))) { u = dd - st; break; } if (dd >= 12.0) st = 4.0; }
			st = 2.0; dd = 0.0;
			for (int q = 0; q < 15; q++) { dd += st; if (!vhole(vec2(x, y + dd))) { dS = dd - st; break; } if (dd >= 12.0) st = 4.0; }
			st = 2.0; dd = 0.0;
			for (int q = 0; q < 15; q++) { dd += st; if (!vhole(vec2(x - dd, y))) { dW = dd - st; break; } if (dd >= 12.0) st = 4.0; }
			st = 2.0; dd = 0.0;
			for (int q = 0; q < 15; q++) { dd += st; if (!vhole(vec2(x + dd, y))) { dE = dd - st; break; } if (dd >= 12.0) st = 4.0; }
			float ch = 44.0 + fvn(x, 0.0, 26.0) * 30.0;                   // 절벽 높이 (울퉁불퉁)
			float dep = min(min(dS, min(dW, dE)), u - ch) + (fh(floor(x / 2.0), floor(y / 2.0)) - 0.5) * 6.0;   // 깊이 (띠가 안 보이게 살짝 섞기)
			c = mix(vec3(26.0, 46.0, 84.0), vec3(3.0, 5.0, 12.0), smoothstep(0.0, 44.0, dep));
			c += vec3(10.0, 24.0, 44.0) * smoothstep(0.6, 0.85, fvn(x, y * 1.6, 30.0)) * (1.0 - smoothstep(6.0, 40.0, dep));   // 아래서 비치는 푸른 냉기
			if (u < ch) {
				// 얼음 절벽: 세로 결 + 아래로 갈수록 어둡게
				float f = u / ch;
				float col = fh(floor(x / 6.0), 41.0);
				c = mix(face0 * 1.1, face1 * 0.55, f) * (0.86 + col * 0.24);
				if (mod(x, 6.0) < 2.0) c *= 0.85;
				if (col > 0.82 && f < 0.7) c = mix(c, rim, 0.45);                  // 빛 받은 얼음 모서리
				if (f > 0.9) c *= 0.6;                                             // 절벽 밑동
			}
			// 고드름: 위 가장자리에서 아래로 뾰족하게
			float ic = mod(x, 14.0);
			float il = 6.0 + fh(floor(x / 14.0), 77.0) * 22.0;
			if (ic >= 4.0 && ic < 8.0 && u < il * (1.0 - abs(ic - 5.0) / 3.0) + 4.0) c = mix(rim, face0, u / il * 0.6);
			if (u < 4.0) c = rim;                                               // 위 가장자리 눈
			if (dS < 6.0) c = mix(face0, rim, 0.55) * (dS < 2.0 ? 1.05 : 0.82);   // 아래 가장자리 (위에서 내려다본 두툼한 얼음 턱)
			else if (dS < 10.0) c = face1 * 0.45;                              // 턱 밑 그림자
			if (dW < 2.0 || dE < 2.0) c = mix(c, rim * 0.75, 0.55);            // 옆 가장자리 (얇게)
		}
	} else {
		float k = e.g < 1.0 ? max(e.g * 160.0, 0.5) : 0.0;   // 아래 바닥까지 거리
		if (k > 0.0 && k <= wallh && voidc < 0.5) {
			float kk = k / wallh;
			float rh = tile > 0.5 ? 10.0 : 9.0;
			float row = floor(y / rh);
			float off = mod(row, 2.0) * (tile > 0.5 ? 11.0 : 7.0);
			float bw = tile > 0.5 ? 22.0 : 15.0;
			float bx = mod(x + off + fh(row, 3.0) * 6.0, bw);
			float by = mod(y, rh);
			float st = fh(floor((x + off) / bw), row);
			float t = 0.25 + kk * 0.6;
			c = mix(face0, face1, t) * (0.85 + st * 0.3);
			if (cob > 0.0) {
				vec3 cb = fcob(x, y, cob);
				c = mix(face0, face1, t) * (0.75 + cb.y * 0.5 - cb.z * 0.25);
				if (cb.x < 2.2) c *= 0.35;
				if (has_vein > 0.5 && cb.y > (lava > 0.5 ? 0.86 : 0.985) && cb.x > 3.5) c = mix(c, vein, 0.6);   // 돌 틈 불씨 (작게)
			} else if (sand > 0.5) {
				// 모래 비탈: 딱딱한 줄 없이 위는 밝고 아래로 갈수록 짙게, 바람 결 줄무늬
				float r2 = wallh - k;
				c = mix(face0, face1, r2 / wallh);
				if (mod(r2 + floor(sin(x * 0.075) * 4.0), 12.0) < 2.0) c *= 1.07;
			} else if (ice > 0.5) {
				// 얼음 벽돌 (16px 줄, 24px 벽돌) + 속에 얼어붙은 그림자
				float r2 = wallh - k;
				float ib = mod(x + floor(r2 / 16.0) * 10.0, 24.0);
				c = mix(face0, face1, 0.15 + kk * 0.55) * (0.92 + st * 0.16);
				if (mod(r2, 16.0) < 2.0 || ib < 2.0) c = face1;
				else if (mod(r2, 16.0) < 4.0 || ib < 4.0) c = mix(c, rim, 0.35);
				float fx = mod(x, 220.0) - 120.0;
				if ((abs(fx) < 6.0 && r2 > 16.0 && r2 < 52.0) || length(vec2(fx, r2 - 14.0)) < 6.0)
					c = mix(c, vec3(16.0, 26.0, 48.0), 0.55);
			} else if (bx < 2.0 || by < 2.0) c *= 0.55;
			if (has_vein > 0.5 && lava > 0.5 && abs(fvn(x, y, 26.0) - 0.5) < 0.03 && fh(floor(x / 8.0), floor(y / 8.0)) < 0.6)
				c = mix(c, vein, 0.95);
			if (sig_web > 0.5 && fh(floor(x / 44.0), 710.0) < 0.4) {
				float r2 = wallh - k;                             // 0 = 벽 위쪽
				float a = 0.55 * (1.0 - r2 / wallh);
				if (mod(x + floor(r2 / 2.0), 10.0) < 2.0 || mod(x - floor(r2 / 3.0), 14.0) < 2.0)
					c = mix(c, vec3(220.0, 216.0, 204.0), a);
			}
				if (sig_arch > 0.5) {
					float wx = mod(x, 168.0);
					float r2 = wallh - k;
					bool win = wx >= 64.0 && wx <= 96.0 && r2 >= 6.0 && r2 <= 50.0;
					if (win) {   // 창은 양옆으로 벽 앞면이 똑같이 이어질 때만 (모서리에 걸린 반쪽 창이 옆선을 따라 번지지 않게)
						vec2 wc = vec2(x - wx + 81.0, y + 1.0) - origin;
						vec4 el = texture(pre, (wc - vec2(20.0, 0.0)) / map_px); vec4 er = texture(pre, (wc + vec2(20.0, 0.0)) / map_px);
						win = max(el.r, er.r) < 0.45 && max(abs(el.g - e.g), abs(er.g - e.g)) * 160.0 < 3.0;
					}
					if (win) {
						float dx = abs(wx - 80.0);
						float arch = r2 - 10.0 - dx * dx / 12.0;
						if (arch >= 0.0 && dx < 12.0 && r2 <= 46.0) {
							c = wx > 80.0 ? vec3(21.0, 32.0, 56.0) : vec3(58.0, 90.0, 138.0);
							if (dx < 1.5 || abs(r2 - 30.0) < 1.5) c = face1 * 0.6;      // 창살
						} else if (arch >= -4.0 && dx < 15.0) c = face0 * 1.15;          // 돌 창틀
					}
				}
				if (k > wallh - 4.0) c = rim;
			if (k < 5.0) c *= 0.7;
		} else if (voidc < 0.5) {
			float n = fvn(x, y, 46.0);
			c = mix(fl0, fl1, n) * 0.78;
			if (has_moss > 0.5) {
				float mn = fvn(x + 3000.0, y, 110.0) + (fvn(x, y, 30.0) - 0.5) * 0.4;
				if (mn > 0.55) c = mix(c, moss * 0.8, min(0.85, (mn - 0.55) * 4.0));
			}
			if (dune > 0.5) {
				float w = sin(x * 0.016 + y * 0.03 + fvn(x, y, 140.0) * 7.0);
				c = vec3(top.r * 1.62 + w * 16.0, top.g * 1.75 + w * 12.0, top.b * 1.7 + w * 9.0);
			}
			if (sand > 0.5) {   // 모래 언덕 윗면: 바람 결
				c = top * (0.94 + fvn(x, y, 90.0) * 0.1);
				if (mod(y + floor(sin(x * 0.06) * 6.0), 14.0) < 2.0) c *= 1.12;
			}
			if (ice > 0.5) c = top * (0.92 + fvn(x, y, 60.0) * 0.14) * (fh(floor(x / 4.0), floor(y / 4.0)) > 0.985 ? 1.1 : 1.0);   // 눈 덮인 윗면
			float bump = (dune > 0.5 || ice > 0.5 || sand > 0.5) ? 0.5 : fvn(x, y, 22.0);
			if (bump > 0.7) c *= vec3(1.18, 1.18, 1.15); else if (bump < 0.25) c *= vec3(0.72, 0.72, 0.74);
				if (cob > 0.0 && fcob(x, y, cob * 2.2).x < 2.0) c *= 0.6;
				if (tile > 0.5) {
					float br = floor(y / 16.0);
					float bx2 = mod(x + mod(br, 2.0) * 12.0, 24.0);
					c = top * (0.85 + fh(floor((x + mod(br, 2.0) * 12.0) / 24.0), br) * 0.35);
					if (bx2 < 2.0 || mod(y, 16.0) < 2.0) c = top * 0.55;
				}
			if (e.r > 0.37) c = rim * (e.r > 0.45 ? 0.9 : 0.72);   // 바닥과 닿는 가장자리
			else if (e.r > 0.29) c *= 0.6;
			if (ceil_dark > 0.0) {
				// 벽 윗면 띠(두께) → 그 너머는 천장 그림자로 점점 어둡게
				vec2 uv = (vec2(x, y) - origin) / map_px;
				float dpx = stk(aux, 0.0, 3.0, uv) * 255.0 * 0.8;
				float dn = dpx + (fvn(x, y, 30.0) - 0.5) * 20.0;
				float capw = 1.0 - smoothstep(30.0, 52.0, dn);          // 벽 윗면(덩어리 위) 넓은 밝은 면
				c = mix(c, mix(c, rim, 0.42) * 1.08, capw);
				c *= mix(1.0, 1.0 - 0.94 * ceil_dark, smoothstep(44.0, 210.0, dn));   // 그 너머 천장 그림자 (세기 = ceil_dark)
			}
		} else {
			float v = fvn(x, y, 160.0);
			c = vec3(top.r + v * 90.0, top.g + v * 34.0, top.b + v * 8.0);
			if (fh(floor(x / 4.0), floor(y / 4.0)) < 0.003) c = vec3(255.0, 170.0, 80.0);
			if (obs > 0.5) {   // 단 아래로 떨어지는 옆면: 아래에서 불빛이 비치고, 가끔 용암이 흘러내려요
				float u = e.b * 96.0;
				if (u < 80.0) {
					float f = u / 80.0;
					vec3 side = mix(face0, face1, 0.4 + f * 0.4) * (0.85 + fh(floor(x / 14.0), floor(u / 10.0)) * 0.3);
					side = mix(side, vec3(184.0, 50.0, 26.0), f * 0.55);
					if (u < 4.0) side = rim;
					else if (mod(x * 7.0 + 3.0, 46.0) < 2.0 && u > 12.0) side = u < 70.0 ? vec3(255.0, 106.0, 30.0) : vec3(255.0, 176.0, 46.0);
					c = mix(side, c, smoothstep(0.75, 1.0, f));
				}
			}
		}
	}
	if (sand > 0.5) {   // 황혼: 넓은 구역마다 노을 주황 ↔ 보랏빛 그늘
		float g = smoothstep(0.3, 0.7, fvn(x + 900.0, y, 1100.0));
		c *= mix(vec3(1.05, 0.93, 0.86), vec3(0.84, 0.76, 1.02), g);
	}
	COLOR = vec4(clamp(c / 255.0, 0.0, 1.0), 1.0);
}
