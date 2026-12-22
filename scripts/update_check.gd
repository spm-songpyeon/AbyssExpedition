class_name UpdateCheck
extends Node
## 새 버전 알림: 게임을 켤 때 한 번, GitHub에 올려 둔 version.json 을 읽어서
## 지금 버전보다 높으면 메인 화면에 알림 창을 띄워요. 인터넷이 없거나 실패하면 아무것도 안 해요.
## version.json 예: {"version": "0.0.5", "url": "구글 드라이브 링크", "note": "바뀐 점 한두 줄"}
## 새 판을 낼 때: project.godot 의 config/version 을 올려서 내보내고 → zip 올리고 → update 브랜치의 version.json 숫자를 올려요.

const URL := "https://raw.githubusercontent.com/spm-songpyeon/AbyssExpedition/update/version.json"
const GOLD := Color(0.95, 0.76, 0.31)
## 공지사항: 최신 버전이면 켤 때 한 번 띄워요. version.json 의 "notice" 가 있으면 그 글, 못 읽으면(인터넷 없음·웹) 이 글
const NOTICE := "0.1.3.1 추가 패치\n· 다섯 막 모두 절벽 지대와 큰 언덕이 생겼어요 (최대 5층). 언덕·절벽 위에도 몬스터가 있어요\n· 높이 규칙: 한 층 차이는 서로 보이고 맞아요. 두 층부터는 위아래 모두 안 보이고 안 맞아요. 몇 층이든 뛰어내릴 수 있어요\n· 짚라인이 다섯 막 모두에 생겼어요 (맵마다 최대 3개, 높은 곳에서 아래로)\n· 검투사(대검·쌍검)·바바리안(광전사): 기본 체력 +25\n· 근접 영웅(검투사·광전사·성기사): 기본 공격 사거리 +32\n· 원정대 전용 쿠폰을 쓸 수 있어요 (받을 슬롯의 원정대 이름으로 확인)\n· 1막: 높은 단과 계단이 생겼어요. 단 끝에서 뛰어내릴 수 있어요\n· 1막: 짚라인 (G로 타기, 줄과 도착 자리가 화면과 미니맵에 보여요)\n· 벽에 매달린 거미가 가까이 가면 줄을 타고 내려와요\n· 용병도 마나를 써요 (최대 마나·재생·스킬 비용이 플레이어와 같아요). 마나 아이템도 용병에게 적용\n· 못 밟는 용암을 없애고 모두 밟을 수 있는 용암으로 바꿨어요\n· 솔플: 하던 맵 그대로 이어하기 (잡은 몹·연 상자·쓴 제단이 다시 나오지 않아요)\n· 저격수·추적자·대검 검투사 걷기 그림, 영웅 테두리 얇게, 미니맵 구분과 물건 그림 개선\n· 막 보스를 잡으면 축복의 정수가 떨어져요 (G로 먹고 축복 선택). 모두 고르면 5초 뒤 마을로 이동\n· 멀티: 막 보스 뒤 축복 카드가 안 보이던 문제 수정 (증강 창과 함께 열렸을 때)\n· 밴시가 벽을 뚫고 다니고 벽 너머 적도 공격해요\n· 그림자 세계수 조합 가격 1200 → 2000G\n· 신화 아이템을 여러 개 살 수 있어요 (같은 신화는 1개), 가진 신화 효과가 모두 작동\n· 강령술사: 밴시를 최대 소환 수만큼 한꺼번에 불러요. 그림자 세계수는 그림자 소환수(체력·피해 40%)도 불러요\n· 부활의 성소: 쓰러진 용병·동료가 있으면 맵 어딘가에 나타나요 (G). 멀티는 10초 자동 부활 대신 성소로 살려요\n· 혼자 할 때 중간 보스 처치·보스 앞 모닥불·상점 이용 때 저장 (튕겨도 그 자리부터)\n· 방마다 몬스터 수 감소 (한 마리 보상이 늘어 총 보상은 같아요), 몬스터 종류는 막 전체에서 무작위\n· 원거리 몬스터가 도망가지 않고 싸워요\n· 5막 추위: 일반 2 · 엘리트 5(특수 공격 7) · 보스 10(패턴 15)\n· 보호막 수련: 보호막이 막아 줘도 맞은 걸로 쳐요\n· 멀티 보물상자: 모두 함께 멈춰서 보고, 증강·축복을 고르는 동안 무적\n· 휴대폰: 상점·보스 앞 모닥불 포탈 이동 버튼\n· 소환 건물은 방마다 1개, 맞아도 밀리지 않아요\n· 성직자 유성: 혼자일 땐 용병이 있어도 적에게, 멀티에선 큰 유성 증강이 안 나와요\n· 테스트서버: 용병 골드 버튼\n· 신화 효과(스택·남은 시간)가 체력바 위 버프 칸에 보여요\n· 광란의 레이피어: 3초 동안 안 때리면 스택이 사라져요\n· 학살자의 쌍검: 스킬 첫 타부터 효과가 들어가요\n· 미니맵: 가 본 곳만 보이고, 내 캐릭터가 늘 가운데에 와요 (전체는 M 큰 지도)\n· 휴대폰: 공격 버튼을 오른쪽 아래 구석에 크게, 모닥불·포털에서도 G 버튼이 떠요\n· 피해 집계: 계속 켜 두기·초기화 버튼\n· 테스트서버판도 켤 때 자동 업데이트를 해요\n· 스킬·아이템·물약·장화 아이콘을 모두 새 그림으로 바꿨어요 (스킬은 종류별 배경색)\n· 원소술사 새 그림 (8방향 걷기·대기)\n· 성기사·바드·건슬링거 스킬 효과 그림 추가\n· 섬광탄: 던진 탄이 날아가서 터져요 (0.2초 뒤 기절)\n· 타격감: 맞은 몬스터가 움찔하며 살짝 밀려요 (보스는 흔들리기만)\n· 내가 맞으면 살짝 밀리고 화면 가장자리가 붉어져요\n· 근접 영웅(검투사·바바리안·성기사) 공격 거리 소폭 증가\n· PC판 자동 업데이트: 이제 켤 때 바뀐 부분만 받아요\n· 신화 아이템 27개 추가 (대장간 신화 탭, 원정당 1개)\n· 상태이상 표시 (기절·둔화·화상·독·감전) + 바드 스킬 그림"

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
			_notice(NOTICE))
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
		_notice(NOTICE)
		return
	var cur := str(ProjectSettings.get_setting("application/config/version", "0"))
	if newer(str(j.version), cur):
		_show(str(j.version), cur, str(j.get("url", "")), str(j.get("note", "")))
	else:
		_notice(str(j.get("notice", NOTICE)))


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
	pc.position = Vector2(360, 220)
	dim.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pc.add_child(v)
	v.add_child(_label("공지사항", 28, GOLD, font))
	var n := _label(txt, 17, Color(0.9, 0.86, 0.78), font_r)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # 패치노트 목록이 들쭉날쭉하지 않게
	v.add_child(n)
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
	v.add_child(_label("새 버전이 나왔어요!", 28, GOLD, font))
	v.add_child(_label("지금 %s  →  새 버전 %s" % [cur, nv], 18, Color.WHITE, font))
	if note != "":
		var n := _label(note, 15, Color(0.85, 0.8, 0.72), font_r)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(n)
	v.add_child(_label("새 파일로 바꿔도 저장(휘장·룬·진행)은 그대로 이어져요.", 14, Color(0.7, 0.9, 0.7), font_r))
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
