extends SceneTree
## Gemini 이펙트 시트 정리: node 없이 Godot 로
## 인자: 원본.png 결과.png
## 1) 오른쪽 아래 Gemini 반짝이 표시(✦, 흰·회색 무채색)를 지워요
## 2) 가로 8칸으로 자르고, 8칸 공통으로 위아래 빈 곳을 잘라 정사각형에 가깝게 맞춰요
## 3) 거의 투명한 먼지 픽셀(알파 < 0.06)을 지워요
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(a[0])
	im.convert(Image.FORMAT_RGBA8)
	var W := im.get_width()
	var H := im.get_height()
	# 1) 표시 지우기: 마지막 칸의 오른쪽 아래 (가로 12% · 세로 45%) 안의 무채색 밝은 픽셀
	var cleared := 0
	var bx0 := W
	var by0 := H
	var bx1 := 0
	var by1 := 0
	for y in range(int(H * 0.5), H):   # 하얀 별의 테두리 상자 찾기
		for x in range(int(W * 0.9), W):
			var c := im.get_pixel(x, y)
			if c.a > 0.5 and c.s < 0.1 and c.v > 0.9:
				bx0 = mini(bx0, x); by0 = mini(by0, y); bx1 = maxi(bx1, x); by1 = maxi(by1, y)
	if bx1 > 0:   # 상자 안: 흰색이 섞인 옅은 픽셀(채도 낮음)까지 지워요. 불·얼음 본래 색은 채도가 높아 남아요
		for y in range(maxi(0, by0 - 4), mini(H, by1 + 5)):
			for x in range(maxi(0, bx0 - 4), mini(W, bx1 + 5)):
				var c := im.get_pixel(x, y)
				if c.a > 0.0 and c.s < 0.45 and c.v > 0.6:
					im.set_pixel(x, y, Color(0, 0, 0, 0))
					cleared += 1
	# 3) 먼지
	for y in H:
		for x in W:
			if im.get_pixel(x, y).a < 0.06:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	# 2) 8칸 공통 세로 범위
	var fw := W / 8.0
	var top := H
	var bot := 0
	for y in H:
		for x in W:
			if im.get_pixel(x, y).a > 0.0:
				top = mini(top, y)
				bot = maxi(bot, y)
				break
	var cw := int(round(fw))
	var ch := bot - top + 1
	var out := Image.create(cw * 8, ch, false, Image.FORMAT_RGBA8)
	for i in 8:
		out.blit_rect(im, Rect2i(int(round(i * fw)), top, cw, ch), Vector2i(i * cw, 0))
	if a.size() > 2 and a[2] == "patch" and bx1 > 0:   # 별이 그림 위에 겹친 경우: 그 자리만 7번째 칸에서 옮겨 와요
		var px0 := bx0 - 26 - int(round(7 * fw))
		var py0 := maxi(0, by0 - 40 - top)
		var pr := Rect2i(cw * 6 + px0, py0, bx1 - bx0 + 53, by1 - top - py0 + 8)
		out.fill_rect(Rect2i(cw * 7 + px0, py0, pr.size.x, pr.size.y), Color(0, 0, 0, 0))
		out.blit_rect(out, pr, Vector2i(cw * 7 + px0, py0))
	out.save_png(a[1])
	print("%s → %s  칸 %dx%d  표시 지운 픽셀 %d" % [a[0].get_file(), a[1].get_file(), cw, ch, cleared])
	quit()
