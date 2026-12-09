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
	return texelFetch(mask, ivec2(i, j), 0).r > 0.5;
}

void fragment() {
	vec2 fp = floor((lp * 8.0 + origin) / 2.0) * 2.0;     // 2px 도트
	float x = fp.x; float y = fp.y;
	int i = int(floor((x - origin.x) / 8.0));
	int j = int(floor((y - origin.y) / 8.0));
	vec3 c = vec3(0.0);
	if (at(i, j)) {
		float t = fvn(x, y, 46.0);
		bool in_b = false;
		if (has_bfl > 0.5) {
			if (boss_sq > 0.5) in_b = max(abs(x - boss.x), abs(y - boss.y)) < boss.z;
			else in_b = length(vec2(x - boss.x, y - boss.y)) < boss.z * (0.9 + 0.1 * fvn(x, y, 50.0));
		}
		c = in_b ? mix(bfl0, bfl1, t) : mix(fl0, fl1, t);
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
		if (hn < 0.06) c *= 0.8; else if (hn > 0.97) c *= 1.15;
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
			} else c *= 0.55;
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
		float sh = 0.0;
		for (int k = 1; k <= 3; k++) {
			if (!at(i, j - k)) { sh = float(4 - k) / 3.0; break; }
		}
		if (sh == 0.0 && (!at(i - 1, j) || !at(i + 1, j))) sh = 0.35;
		c *= 1.0 - 0.42 * sh;
	} else {
		float k = 0.0;
		for (int q = 1; q <= 8; q++) {
			if (at(i, j + q)) { k = (origin.y + float(j + q) * 8.0) - y; break; }
		}
		if (k > 0.0 && k <= 64.0) {
			float kk = k / 64.0;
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
				if (has_vein > 0.5 && cb.y > (lava > 0.5 ? 0.86 : 0.97)) c = mix(c, vein, 0.75);
			} else if (bx < 2.0 || by < 2.0) c *= 0.55;
			if (has_vein > 0.5 && lava > 0.5 && abs(fvn(x, y, 26.0) - 0.5) < 0.03 && fh(floor(x / 8.0), floor(y / 8.0)) < 0.6)
				c = mix(c, vein, 0.95);
			if (sig_web > 0.5 && fh(floor(x / 44.0), 710.0) < 0.4) {
				float r2 = 64.0 - k;                             // 0 = 벽 위쪽
				float a = 0.55 * (1.0 - r2 / 64.0);
				if (mod(x + floor(r2 / 2.0), 10.0) < 2.0 || mod(x - floor(r2 / 3.0), 14.0) < 2.0)
					c = mix(c, vec3(220.0, 216.0, 204.0), a);
			}
				if (sig_arch > 0.5) {
					float wx = mod(x, 168.0);
					float r2 = 64.0 - k;
					if (wx >= 66.0 && wx <= 94.0 && r2 >= 8.0 && r2 <= 48.0) {
						float dx = abs(wx - 80.0);
						float arch = r2 - 10.0 - dx * dx / 12.0;
						if (arch >= 0.0 && dx < 12.0 && r2 <= 46.0) {
							c = wx > 80.0 ? vec3(21.0, 32.0, 56.0) : vec3(58.0, 90.0, 138.0);
							if (dx < 1.5 || abs(r2 - 30.0) < 1.5) c = face1 * 0.6;      // 창살
						} else if (arch >= -4.0 && dx < 15.0) c = face0 * 1.15;          // 돌 창틀
					}
				}
				if (k > 60.0) c = rim;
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
			float bump = dune > 0.5 ? 0.5 : fvn(x, y, 22.0);
			if (bump > 0.7) c *= vec3(1.18, 1.18, 1.15); else if (bump < 0.25) c *= vec3(0.72, 0.72, 0.74);
				if (cob > 0.0 && fcob(x, y, cob * 2.2).x < 2.0) c *= 0.6;
				if (tile > 0.5) {
					float br = floor(y / 16.0);
					float bx2 = mod(x + mod(br, 2.0) * 12.0, 24.0);
					c = top * (0.85 + fh(floor((x + mod(br, 2.0) * 12.0) / 24.0), br) * 0.35);
					if (bx2 < 2.0 || mod(y, 16.0) < 2.0) c = top * 0.55;
				}
			if (at(i - 1, j) || at(i + 1, j) || at(i, j - 1)) c = rim * 0.85;
		} else {
			float v = fvn(x, y, 160.0);
			c = vec3(top.r + v * 90.0, top.g + v * 34.0, top.b + v * 8.0);
			if (fh(floor(x / 4.0), floor(y / 4.0)) < 0.003) c = vec3(255.0, 170.0, 80.0);
		}
	}
	COLOR = vec4(clamp(c / 255.0, 0.0, 1.0), 1.0);
}
