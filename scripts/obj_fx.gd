extends Node2D
const ObjFX = preload("res://scripts/obj_fx.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 맵에 놓인 물건 그림 (모닥불·축복의 정수·포털·보물상자): art/obj/*.png 여러 칸을 돌려요.
## 그림은 tools/sprite/pfx_make.mjs 로 뽑아요 (pixelfx). 칸 정보도 그 도구가 알려 줘요.

## 그림을 만든 pixelfx 의 저작권 문구 (게임에 함께 들어가야 해요)
const NOTICE := "Pixel effects: pixelfx (https://github.com/patch-gg/pixelfx) - MIT License, Copyright (c) 2026 Patch, Copyright (c) 2026 Hugo Duprez. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."

## ox, oy: 한 칸 안에서 발밑 자리
const SHEET := {
	"fire": {"w": 83, "h": 96, "ox": 41, "oy": 83, "n": 36, "cols": 7, "fps": 12.0},
	"orb": {"w": 76, "h": 99, "ox": 38, "oy": 93, "n": 30, "cols": 7, "fps": 12.5},
	"portal": {"w": 117, "h": 103, "ox": 59, "oy": 95, "n": 30, "cols": 6, "fps": 12.5},
	"chest": {"w": 86, "h": 76, "ox": 43, "oy": 63, "n": 27, "cols": 5, "fps": 15.0},
}

var id := "fire"
var k := 2.0          # 배율
var t := 0.0
var _tex: Texture2D


static func make(what: String, scale_by: float) -> ObjFX:
	var o := ObjFX.new()
	o.id = what
	o.k = scale_by
	o._tex = DB.tex("res://art/obj/%s.png" % what)
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return o


## 막 색 입히기 (포털)
func tint(c: Color) -> void:
	if material == null:
		material = ShaderMaterial.new()
		(material as ShaderMaterial).shader = load("res://shaders/portal_tint.gdshader")
	(material as ShaderMaterial).set_shader_parameter("tint", c)


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _draw() -> void:
	frame(self, _tex, id, int(t * float(SHEET[id].fps)) % int(SHEET[id].n), Vector2.ZERO, k)


## 한 칸 그리기: p = 발밑 자리
static func frame(c: CanvasItem, tx: Texture2D, what: String, i: int, p: Vector2, s: float, col := Color.WHITE) -> void:
	if tx == null:
		return
	var m: Dictionary = SHEET[what]
	var src := Rect2((i % int(m.cols)) * int(m.w), (i / int(m.cols)) * int(m.h), m.w, m.h)
	c.draw_texture_rect_region(tx, Rect2(p - Vector2(m.ox, m.oy) * s, src.size * s), src, col)
