class_name UpdateCheck
extends Node
## 새 버전 알림: 게임을 켤 때 한 번, GitHub에 올려 둔 version.json 을 읽어서
## 지금 버전보다 높고 자동 업데이트로 못 바꾸는 판(뼈대가 바뀜)이면 메인 화면에 알림 창을 띄워요. 인터넷이 없거나 실패하면 아무것도 안 해요.
## version.json 예: {"version": "0.0.5", "url": "구글 드라이브 링크", "note": "바뀐 점 한두 줄"}
## 새 판을 낼 때: project.godot 의 config/version 을 올려서 내보내고 → zip 올리고 → update 브랜치의 version.json 숫자를 올려요.

const Fit := preload("res://scripts/phone_fit.gd")   # 휴대폰 화면 맞춤 (창 키우기 · 세로 화면)
const URL := "https://raw.githubusercontent.com/spm-songpyeon/AbyssExpedition/update/version.json"
const GOLD := Color(0.95, 0.76, 0.31)
## 새 패치 뒤 처음 켜면 패치노트 창(data/patch.json)을 열어요.
## 급한 공지는 version.json 의 "news" 에 적으면 켤 때마다 떠요 (예전 "notice" 는 옛 판만 읽어요)
const PatchWin = preload("res://scripts/patch_win.gd")

static var done := false        # 한 번 켤 때 한 번만 확인 (메인 화면으로 돌아와도 다시 안 물어봐요)

var font: Font
var font_r: Font
var _http: HTTPRequest


func _init(f: Font, fr: Font) -> void:
	font = f
	font_r = fr


func _ready() -> void:
	if done:
		return
	done = true
	var test := OS.get_environment("AE_UPD_TEST")   # 시험용: 인터넷 대신 이 글을 version.json 으로 써요
	if test != "":
		_got(test)
		return
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	add_child(_http)
	_http.request_completed.connect(func(res: int, code: int, _h, body: PackedByteArray):
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			_got(body.get_string_from_utf8())
		else:
			PatchWin.auto(get_parent()))
	_http.request(URL + "?t=%d" % Time.get_unix_time_from_system())


static func newer(a: String, b: String) -> bool:   # a 가 b 보다 높은 버전인지 (0.0.10 > 0.0.9)
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false


func _got(txt: String) -> void:
	var j = JSON.parse_string(txt)
	if typeof(j) != TYPE_DICTIONARY or not j.has("version"):
		PatchWin.auto(get_parent())
		return
	var cur := str(ProjectSettings.get_setting("application/config/version", "0"))
	if Updater.need_exe and newer(str(j.version), cur):   # 보통은 자동 업데이트가 알아서 받아서, 새로 받으라는 창이 필요 없어요
		_show(str(j.version), cur, str(j.get("apk" if OS.has_feature("mobile") else "url", "")), str(j.get("note", "")))
	else:
		PatchWin.auto(get_parent())
		_notice(str(j.get("news", "")))


## 공지사항 창 (글이 비어 있으면 안 띄워요)
func _notice(txt: String) -> void:
	if txt.strip_edges() == "":
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(560, 0)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	cc.add_child(pc)
	Fit.win(cc, pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pc.add_child(v)
	v.add_child(_label("공지사항", 28, GOLD, font))
	var n := _label(txt, 17, Color(0.9, 0.86, 0.78), font_r)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # 패치노트 목록이 들쭉날쭉하지 않게
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()   # 글이 길면 스크롤 (확인 버튼이 화면 밖으로 안 나가게)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(508, 60)
	sc.add_child(n)
	v.add_child(sc)
	n.resized.connect(func(): sc.custom_minimum_size.y = minf(n.size.y, 400.0))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	h.add_child(_btn("확인", func(): layer.queue_free()))


func _show(nv: String, cur: String, url: String, note: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(dim)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(520, 0)
	pc.position = Vector2(380, 200)
	dim.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	v.add_child(_label("새 버전이 나왔습니다", 28, GOLD, font))
	v.add_child(_label("지금 %s  →  새 버전 %s" % [cur, nv], 18, Color.WHITE, font))
	if note != "":
		var n := _label(note, 15, Color(0.85, 0.8, 0.72), font_r)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(n)
	v.add_child(_label("새 파일로 바꿔도 저장(휘장·룬·진행)은 그대로 이어집니다.", 14, Color(0.7, 0.9, 0.7), font_r))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	if url != "":
		h.add_child(_btn("받으러 가기", func(): OS.shell_open(url)))
	else:
		v.add_child(_label("게임을 받았던 곳에서 새 파일을 받아 주세요.", 14, Color(0.85, 0.8, 0.72), font_r))
	h.add_child(_btn("나중에", func(): layer.queue_free()))


func _label(s: String, sz: int, c: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "  %s  " % t
	b.custom_minimum_size = Vector2(170, 48)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b
