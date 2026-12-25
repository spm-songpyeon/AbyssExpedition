shader_type canvas_item;
render_mode blend_disabled, unshaded;
// 맵에 들어갈 때 딱 한 번 그려 두는 밑그림 (world.gd _field_pre). field2.gdshader 가 이 그림만 읽어서 가벼워요
// 1번째: 8px 칸 마스크 → 매끈한 테두리 (R, 0.5 = 벽과 바닥의 경계)
// 2번째: R 테두리 · G 벽에서 아래 바닥까지 거리(÷160px) · B 바닥에서 위쪽 벽까지 거리(÷96px), 벽에서는 위쪽 바닥까지(÷192px) · A 벽에 가까운 정도
uniform sampler2D src : filter_linear, repeat_disable;
uniform int pass_no = 0;
uniform vec2 px;      // 밑그림 전체 크기 (게임 px)

float s(vec2 p) { return texture(src, p / px).r; }

void fragment() {
	vec2 p = UV * px;
	if (pass_no == 0) {
		float m = 0.0;
		for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
			float w = (3.0 - abs(float(i))) * (3.0 - abs(float(j)));
			m += w * s(p + vec2(float(i), float(j)) * 5.0);
		}
		COLOR = vec4(m / 81.0, 0.0, 0.0, 1.0);
	} else {
		float m = s(p);
		float g = 1.0; float b = 1.0;
		if (m <= 0.5) {
			float a = m;
			for (int q = 1; q <= 40; q++) {
				float v = s(p + vec2(0.0, float(q) * 4.0));
				if (v > 0.5) { g = (float(q) - (v - 0.5) / max(v - a, 0.001)) * 4.0 / 160.0; break; }
				a = v;
			}
			a = m;
			for (int q = 1; q <= 48; q++) {   // 3막: 허공 위쪽의 바닥까지 (떨어지는 옆면)
				float v = s(p - vec2(0.0, float(q) * 4.0));
				if (v > 0.5) { b = (float(q) - (v - 0.5) / max(v - a, 0.001)) * 4.0 / 192.0; break; }
				a = v;
			}
		} else {
			g = 0.0;
			float a = m;
			for (int q = 1; q <= 24; q++) {
				float v = s(p - vec2(0.0, float(q) * 4.0));
				if (v < 0.5) { b = (float(q) - (0.5 - v) / max(a - v, 0.001)) * 4.0 / 96.0; break; }
				a = v;
			}
		}
		float n = 0.0;
		for (int q = 0; q < 12; q++) {
			float an = float(q) * 0.5236;
			n += (s(p + vec2(cos(an), sin(an)) * 26.0) < 0.5 ? 1.0 : 0.0) + (s(p + vec2(cos(an + 0.26), sin(an + 0.26)) * 13.0) < 0.5 ? 1.0 : 0.0);
		}
		COLOR = vec4(m, g, b, n / 24.0);
	}
}
