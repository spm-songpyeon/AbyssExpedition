shader_type canvas_item;
render_mode unshaded;
// 시야 안개 (scripts/fog.gd): 안 가 본 곳은 완전한 암흑, 가 본 곳은 지형만 어렴풋이, 눈이 닿는 곳은 또렷하게
uniform sampler2D ex : filter_linear, repeat_disable;   // 가 본 정도 (칸마다 한 점)
uniform vec2 org;
uniform vec2 size;
uniform vec4 eye[12];     // 자리 xy · 또렷한 거리 · 완전히 안 보이는 거리
uniform int n = 0;
uniform float dim = 0.6;  // 가 봤지만 지금은 안 보이는 곳의 밝기
varying vec2 wp;

void vertex() { wp = VERTEX; }

void fragment() {
	float v = 0.0;
	for (int i = 0; i < n; i++) {
		float d = 1.0 - smoothstep(eye[i].z, eye[i].w, distance(wp, eye[i].xy));
		v = max(v, d);
	}
	float e = smoothstep(0.0, 1.0, texture(ex, (wp - org) / size).r);
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - max(v, e * dim));
}
