shader_type canvas_item;
// 회색 포털 그림에 막 색을 입혀요: 어두운 곳은 막 색을 어둡게, 밝은 곳은 흰색 쪽으로
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = c.r;
	vec3 lo = tint.rgb * (l / 0.62);
	vec3 hi = mix(tint.rgb, vec3(1.0), (l - 0.62) / 0.38);
	COLOR = vec4(l < 0.62 ? lo : hi, c.a) * COLOR.a;
	COLOR.a = c.a;
}
