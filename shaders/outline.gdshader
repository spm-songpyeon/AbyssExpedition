shader_type canvas_item;
// 캐릭터·몬스터 테두리: 색(COLOR.r)이 4 이상이면 "테두리 도장"으로 그려요.
// → 그림 모양만 따서 (COLOR.rgb - 4) 한 가지 색으로 칠해요. 나머지는 보통처럼 그림 × 색.
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (COLOR.r >= 4.0) {
		COLOR = vec4(COLOR.rgb - 4.0, t.a * COLOR.a);
	} else {
		COLOR = t * COLOR;
	}
}
