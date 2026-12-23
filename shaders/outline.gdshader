shader_type canvas_item;
// 캐릭터·몬스터 그림. 칠하는 색(mc.r)이 크면 "모양 도장"으로 그려요.
//  · 4 ~ 7.5 : 그림 모양만 따서 (색 - 4) 한 가지 색으로 (몬스터 테두리 · 흰 번쩍임 · 잔상)
//  · 8 이상   : 반투명한 가장자리까지 꽉 채운 모양, 색은 (색 - 8) (영웅의 진한 테두리)
//  · 그 밖     : 보통처럼 그림 × 색
// 주의: fragment 의 COLOR 에는 그림 색이 이미 곱해져 있어서, 칠하는 색은 vertex 에서 따로 받아요.
// real: 0 = 지금까지의 진하고 어두운 색 (그림 색을 두 번 곱한 것) · 1 = 원래 그림 색
uniform float real = 0.0;
varying vec4 mc;
void vertex() {
	mc = COLOR;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (mc.r >= 7.5) {
		COLOR = vec4(mc.rgb - 8.0, smoothstep(0.0, 0.25, t.a) * mc.a);
	} else if (mc.r >= 4.0) {
		COLOR = vec4(mc.rgb - 4.0, t.a * mc.a);
	} else {
		COLOR = vec4(mix(t.rgb * t.rgb, t.rgb, real), t.a) * mc;
	}
}
