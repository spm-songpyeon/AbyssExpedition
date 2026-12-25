extends Node2D
const ObjFX = preload("res://scripts/obj_fx.gd")   # class_name 을 쓰면 PC판 뼈대가 바뀌어서 이렇게 불러요
## 맵에 놓인 물건 그림 (모닥불·축복의 정수·포털·보물상자, 3·4·5막의 화로·횃불·용암 불기둥): art/obj/*.png 여러 칸을 돌려요.
## 그림은 tools/sprite/pfx_make.mjs 로 뽑아요 (pixelfx). 칸 정보도 그 도구가 알려 줘요.

## 그림을 만든 pixelfx 의 저작권 문구 (게임에 함께 들어가야 해요)
const NOTICE := "Pixel effects: pixelfx (https://github.com/patch-gg/pixelfx) - MIT License, Copyright (c) 2026 Patch, Copyright (c) 2026 Hugo Duprez. Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."

## ox, oy: 한 칸 안에서 발밑 자리
const SHEET := {
	"fire": {"w": 83, "h": 96, "ox": 41, "oy": 83, "n": 36, "cols": 7, "fps": 12.0},
	"orb": {"w": 76, "h": 99, "ox": 38, "oy": 93, "n": 30, "cols": 7, "fps": 12.5},
	"portal": {"w": 117, "h": 103, "ox": 59, "oy": 95, "n": 30, "cols": 6, "fps": 12.5},
	"chest": {"w": 86, "h": 76, "ox": 43, "oy": 63, "n": 27, "cols": 5, "fps": 15.0},
	"brazier": {"w": 59, "h": 119, "ox": 29, "oy": 118, "n": 24, "cols": 7, "fps": 8.0},
	"torch": {"w": 40, "h": 94, "ox": 19, "oy": 79, "n": 16, "cols": 7, "fps": 8.0},
	"torch_ice": {"w": 40, "h": 94, "ox": 19, "oy": 79, "n": 16, "cols": 7, "fps": 8.0},
	"geyser": {"w": 161, "h": 107, "ox": 89, "oy": 91, "n": 46, "cols": 6, "fps": 9.0},
}

var id := "fire"
var k := 2.0          # 배율
var t := 0.0
var gap := 0.0        # 한 번 끝나고 쉬는 시간 (용암 불기둥)
var lamp: Light2D     # 함께 깜빡이는 빛
var _lamp_e := 0.0
var _i := -1
var _tex: Texture2D


static func make(what: String, scale_by: float) -> ObjFX:
	var o := ObjFX.new()
	o.id = what
	o.k = scale_by
	o._tex = DB.tex("res://art/obj/%s.png" % what)
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return o


## 맵 소품용: 화면에 보일 때만 움직여요. start = 시작 시간 (나란히 있어도 똑같이 안 움직이게)
static func prop(what: String, scale_by: float, start: float) -> ObjFX:
	var o := make(what, scale_by)
	o.t = start
	var m: Dictionary = SHEET[what]
	var v := VisibleOnScreenNotifier2D.new()
	v.rect = Rect2(-Vector2(m.ox, m.oy) * scale_by, Vector2(m.w, m.h) * scale_by).grow(80.0)
	v.screen_entered.connect(o.set_process.bind(true))
	v.screen_exited.connect(o.set_process.bind(false))
	o.add_child(v)
	o.set_process(false)
	return o


## 막 색 입히기 (포털)
func tint(c: Color) -> void:
	if material == null:
		material = ShaderMaterial.new()
		(material as ShaderMaterial).shader = load("res://shaders/portal_tint.gdshader")
	(material as ShaderMaterial).set_shader_parameter("tint", c)


func _process(dt: float) -> void:
	t += dt
	var m: Dictionary = SHEET[id]
	var i := int(fmod(t, float(m.n) / float(m.fps) + gap) * float(m.fps))
	if lamp:
		if _lamp_e == 0.0:
			_lamp_e = lamp.energy
		if gap > 0.0:   # 불기둥이 솟을 때만 밝아져요
			lamp.energy = _lamp_e * smoothstep(8.0, 13.0, i) * (1.0 - smoothstep(26.0, 34.0, i))
		else:
			lamp.energy = _lamp_e * (0.92 + 0.08 * sin(t * 9.0) + 0.05 * sin(t * 23.0))
	if i != _i:
		_i = i
		queue_redraw()


func _draw() -> void:
	var m: Dictionary = SHEET[id]
	var i := int(fmod(t, float(m.n) / float(m.fps) + gap) * float(m.fps))
	if i < int(m.n):
		frame(self, _tex, id, i, Vector2.ZERO, k)


## 한 칸 그리기: p = 발밑 자리
static func frame(c: CanvasItem, tx: Texture2D, what: String, i: int, p: Vector2, s: float, col := Color.WHITE) -> void:
	if tx == null:
		return
	var m: Dictionary = SHEET[what]
	var src := Rect2((i % int(m.cols)) * int(m.w), (i / int(m.cols)) * int(m.h), m.w, m.h)
	c.draw_texture_rect_region(tx, Rect2(p - Vector2(m.ox, m.oy) * s, src.size * s), src, col)
