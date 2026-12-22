shader_type canvas_item;
// 밟을 수 있는 용암 하나 (world.gd _build_haz). 테두리 모양은 world.gd lava_edge() 와 같은 식이라, 보이는 곳 = 데는 곳이에요.
// 2px 도트. 무늬는 천천히 일렁여요.
uniform float r = 90.0;
uniform float a = 0.0;
varying vec2 lp;

void vertex() { lp = VERTEX; }

float fh(float x, float y) {
	uint h = uint(int(x)) * 374761393u + uint(int(y)) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967296.0;
}
float fvn(float x, float y, float s) {
	x /= s; y /= s;
	float xi = floor(x); float yi = floor(y);
	float u = x - xi; float v = y - yi;
	u = u * u * (3.0 - 2.0 * u); v = v * v * (3.0 - 2.0 * v);
	return mix(mix(fh(xi, yi), fh(xi + 1.0, yi), u), mix(fh(xi, yi + 1.0), fh(xi + 1.0, yi + 1.0), u), v);
}
// 테두리까지 거리 (안쪽 = 마이너스)
float edge(vec2 p) {
	vec2 q = vec2(p.x, p.y * 1.2);
	float t = atan(q.y, q.x);
	return length(q) - r * (1.0 + 0.09 * sin(2.0 * t + a) + 0.07 * sin(3.0 * t + 2.3 * a) + 0.05 * sin(5.0 * t + 1.7 * a));
}

void fragment() {
	vec2 p = floor(lp / 2.0) * 2.0;
	vec2 b = floor(lp / 6.0) * 6.0;
	float d = edge(p) + (fh(b.x + 4000.0, b.y + 4000.0) - 0.5) * 5.0;
	float t = floor(TIME * 8.0) / 8.0;
	float x = p.x + a * 500.0 + 4000.0; float y = p.y + 4000.0;
	if (d > 9.0) {                      // 둘레로 번지는 불빛
		float g = clamp(1.0 - (d - 9.0) / 26.0, 0.0, 1.0);
		COLOR = vec4(1.0, 0.36, 0.1, g * g * (0.26 + 0.05 * sin(TIME * 2.0 + a)));
	} else if (d > 0.0) {               // 검게 굳은 가장자리
		float n = fh(floor(x / 4.0), floor(y / 4.0));
		vec3 c = mix(vec3(22.0, 15.0, 14.0), vec3(52.0, 36.0, 31.0), n);
		if (d < 3.0 && n > 0.55) c = vec3(150.0, 44.0, 20.0);     // 틈으로 비치는 불씨
		COLOR = vec4(c / 255.0, 1.0);
	} else {
		float wx = x + 7.0 * sin(y * 0.035 + t * 0.7); float wy = y + 7.0 * sin(x * 0.03 + t * 0.55);
		float n = fvn(wx, wy, 18.0);
		vec3 c = n > 0.72 ? vec3(255.0, 240.0, 160.0) : (n > 0.45 ? vec3(255.0, 106.0, 30.0) : (n > 0.3 ? vec3(255.0, 176.0, 46.0) : vec3(184.0, 50.0, 26.0)));
		if (d > -4.0) c = vec3(184.0, 50.0, 26.0);                // 가장자리는 식어서 붉게
		if (lp.y < 0.0 && edge(p - vec2(0.0, 8.0)) > 0.0) c *= 0.62;   // 위쪽 턱 그림자 (움푹해 보이게)
		COLOR = vec4(c / 255.0, 1.0);
	}
}
