class_name SheetFX
extends Node2D
## 그림 이펙트: 가로 8칸 그림(art/fx/*.png)을 한 번 재생하고 사라져요.
## 스킬 이펙트 그림 (docs/스킬이펙트_요청문.md). 그림이 없으면 아무것도 안 해요 (원래 고리·파편 효과는 그대로).

const N := 8
const PATH := "res://art/fx/%s.png"

var tex: Texture2D
var life := 0.5
var t := 0.0
var wpx := 100.0      # 한 칸을 그릴 가로 크기 (px)
var f0 := 0           # 재생할 칸 범위 (기본: 8칸 전부)
var f1 := N - 1
var loop_fps := 0.0     # > 0 이면 반복 재생 (몸에 붙는 방패·오라). life < 0 이면 지울 때까지
var mv_a := Vector2.INF  # 날아가는 그림: a 에서 b 로 (life 동안)
var mv_b := Vector2.ZERO
var base := Vector2.INF  # 몸에 붙은 그림: 원래 자리 (캐릭터가 뛰어오르면 같이 올라가요. 발밑 장판은 땅에 남아요)


## 때리는 이펙트의 박자 (유튜브에서 잰 참고 게임: 맞고 0.07초 안에 가장 커지고, 한두 칸 버틴 뒤 천천히 흩어져요)
## 우리 그림은 거의 다 4번째 칸이 가장 커서, 똑같은 간격으로 넘기면 맞은 뒤 0.11~0.22초나 지나 터졌어요
## 칸마다 머무는 시간의 비율. 오래 깔리는 장판(PACE_MAX 보다 긴 것)은 예전처럼 똑같은 간격으로 넘겨요
const PACE := [0.05, 0.06, 0.07, 0.24, 0.17, 0.15, 0.14, 0.12]
const PACE_MAX := 0.62
static func pace_at(u: float, a0: int, a1: int) -> int:
	var sum := 0.0
	for i in range(a0, a1 + 1):
		sum += float(PACE[i])
	var c := 0.0
	for i in range(a0, a1 + 1):
		c += float(PACE[i]) / sum
		if u < c:
			return i
	return a1


static var _fill := {}   # 그림 이름 → 가장 크게 퍼진 칸에서 내용이 차지하는 가로 비율 (칸 폭 = 1)


## 가장 크게 퍼진 칸의 내용 폭 / 칸 폭 (투명 여백 제외). 범위와 그림 크기를 맞출 때 써요
static func fill(id: String) -> float:
	if _fill.has(id):
		return _fill[id]
	var tx := DB.tex(PATH % id)
	var best := 1.0
	if tx:
		var im := tx.get_image()
		if im:
			if im.is_compressed():
				im.decompress()
			var fw := im.get_width() / N
			var mx := 0
			var my := 0
			var by := 0
			for i in N:
				var r := im.get_region(Rect2i(i * fw, 0, fw, im.get_height())).get_used_rect()
				if r.size.x > mx:
					mx = r.size.x
					my = r.size.y
					by = r.end.y
			if mx > 0:
				best = float(mx) / fw
				_fill[id + ":h"] = float(my) / fw   # 같은 칸의 내용 높이 (칸 폭 = 1)
				_fill[id + ":b"] = (float(by) - im.get_height() / 2.0) / fw   # 내용 아래 끝 (칸 가운데 기준)
	_fill[id] = best
	return best


## 렉 줄이기: 내 영웅 스킬 그림을 막이 시작할 때 미리 읽어 둬요 (처음 쓸 때 멈칫하지 않게)
## 새 그림도 이름이 영웅 앞글자로 시작하면 (예: trk_새스킬.png) 자동으로 미리 읽어요
const WARM := {"glad": ["glad_", "dual_"], "trk": ["trk_"], "sni": ["sni_", "mag_"], "pri": ["pri_", "jdg_"],
	"nec": ["nec_"], "ele": ["ele_", "arc_"], "gun": ["gun_"], "pal": ["pal_"], "bard": ["bard_"], "barb": ["barb_"]}
static func warm(hero: String) -> void:
	var pre: Array = WARM.get(hero, [hero + "_"])
	for f in ResourceLoader.list_directory("res://art/fx/"):
		if not f.ends_with(".png"):
			continue
		for p in pre:
			if f.begins_with(p):
				fill(f.get_basename())   # 그림 읽기 + 크기 재기 (둘 다 처음에 무거워요)
				break


## 이 그림이 내 화면에 정말 나오는지 (그림이 있고, 렉 줄이기로 끄지 않았고). 아니면 예전 범위 원(FX.ring)을 대신 그려요
static func shown(id: String) -> bool:
	return id != "" and has(id) and not skip()


static func has(id: String) -> bool:
	return DB.tex(PATH % id) != null


## 범위 반경 r 에 딱 맞게: 가장 크게 퍼진 순간의 그림 폭 = 지름 2r
## flat: 바닥에 깔리는 고리 — 원래 범위 고리(FX.ring)처럼 위아래 0.62 로 눌린 모양에 맞춰요
## alpha: 불투명도 (보스 경고 장판이 비쳐 보이게 1 보다 작게)
## ground: 바닥에 깔리는 그림 — 캐릭터·몬스터 아래에 그려요 (기본: flat 이면 바닥)
## 가벼운 모드: 이 그림을 내 화면에서 건너뛸지 (남에게 보내는 건 그대로 보내요)
## 1 = 다른 사람 효과(받은 것)만 건너뜀 · 2 = 모두 건너뜀. 스킬 효과 그림만 해당 (몬스터·보스 경고 표시는 그대로)
static func skip() -> bool:
	var lv: int = Game.lite_level()
	return lv >= 2 or (lv == 1 and Net.mute > 0)


## 피해 범위를 보여 주는 바닥 그림: 실제 범위(동그란 원)에 꼭 맞춰요. 나머지 flat 그림은 0.62 로 눌러요
const ROUND := ["glad_spin", "glad_charge_land", "glad_slam", "trk_snare_area", "trk_thorn_area", "trk_rain_area", "jdg_purge", "jdg_brand", "barb_leap_hit", "barb_leap_crack",
	"pal_judge_area", "ele_frost_burst", "ele_meteor_hit", "arc_mirror_burst", "arc_crush", "nec_scream_burst", "nec_bone_break"]
static func area(parent: Node, id: String, p: Vector2, r: float, life_s: float = 0.5, flat: bool = false, alpha: float = 0.8, ground: int = -1) -> void:
	var w := r * 2.0 / fill(id)
	var sy := 1.0
	var hh: float = float(_fill.get(id + ":h", 0.0)) * w
	if flat and hh > 0.0:
		sy = r * 2.0 * (1.0 if id in ROUND else 0.62) / hh
	var at := p
	if ground == 1 and not flat and _fill.has(id + ":b"):   # 위에 불꽃이 붙은 바닥 그림: 아래 끝을 범위 고리 아래 끝(0.62r)에 맞춰요
		at.y += r * 0.62 - float(_fill[id + ":b"]) * w
	play(parent, id, at, w, life_s, 0.0, sy, alpha, 0, N - 1, (ground == 1) or (ground == -1 and flat))


## id: 그림 이름 (예: ele_fire_hit) · p: 가운데 · w: 한 칸을 그릴 가로 크기 · life_s: 재생 시간
## 몸에 붙어 반복 재생 (방패·오라·불 고리): node 를 따라다녀요. life_s < 0 이면 node 가 사라지거나 직접 지울 때까지
## off: 발밑 기준 위치 · w: 칸 가로 크기 · behind: 몸 뒤(아래)에 그리기
## 멀티: 붙는 그림은 각자 화면에서만 그려요 (상대 몸에 붙이려면 따로 동기화가 필요해요)
static func attach(node: Node2D, id: String, w: float, life_s: float, off := Vector2(0, -40), alpha := 0.85, behind := false, fps := 12.0, sy := 1.0) -> SheetFX:
	var tx := DB.tex(PATH % id)
	if tx == null or not is_instance_valid(node) or skip():
		return null
	var f := SheetFX.new()
	f.tex = tx
	f.position = off
	if off.y <= -20.0:
		f.base = off
	f.wpx = w
	f.life = life_s
	f.loop_fps = fps
	f.modulate.a = alpha
	f.scale.y = sy
	f.z_index = -1 if behind else 1
	node.add_child(f)
	return f


## 떨어지는 그림 (운석): life 동안 a → b 로 움직이며 8칸 재생. a·b 는 그림 가운데 자리
static func fly(parent: Node, id: String, a: Vector2, b: Vector2, life_s: float, w: float, rot := 0.0) -> void:
	var tx := DB.tex(PATH % id)
	if tx == null:
		return
	if Net.send_ok():
		Net.fx("sheetfly", [id, a, b, life_s, w, rot])
	if skip():
		return
	SheetBatch.on(parent, 6).add(tx, a, w, life_s, rot, 1.0, 1.0, 0, N - 1, a, b)   # 하늘에서 떨어져요: 캐릭터·경고 장판 위


## 두 점을 잇는 줄기 (연쇄 번개): 그림 머리가 b 쪽. thick = 그릴 굵기(px) · 칸 a0~a1 만 재생
static func beam(parent: Node, id: String, a: Vector2, b: Vector2, life_s: float = 0.3, thick: float = 70.0, a0: int = 0, a1: int = N - 1) -> void:
	var tx := DB.tex(PATH % id)
	if tx == null:
		return
	var w := a.distance_to(b) / fill(id)
	var h := w * tx.get_height() / (tx.get_width() / float(N))
	play(parent, id, (a + b) / 2.0, w, life_s, (b - a).angle(), thick / maxf(1.0, h), 1.0, a0, a1)


## 돌진 자국: 시작한 자리에서 캐릭터 뒤로 길어지고, 멈추면 흩어져요. 캐릭터를 가리지 않게 뒤에 그려요
## (전에는 달리기도 전에 도착할 곳까지 한꺼번에 그려져서, 몸보다 자국이 먼저 갔어요)
## who: 따라갈 플레이어 (다른 사람 화면에서는 null → 빠르기로 계산)
const RUN_OUT := 0.2   # 멈춘 뒤 흩어지는 시간
static func run(parent: Node, id: String, a: Vector2, ang: float, dist: float, spd: float, thick: float, who: Node2D = null) -> void:
	var tx := DB.tex(PATH % id)
	if tx == null:
		return
	if Net.send_ok():
		Net.fx("sheetrun", [id, a, ang, dist, spd, thick])
	if skip():
		return
	var w := dist / fill(id)
	var h := w * tx.get_height() / (tx.get_width() / float(N))
	SheetBatch.on(parent, -24).add(tx, a, w, dist / spd + RUN_OUT, ang, thick / maxf(1.0, h), 1.0, 0, N - 1, Vector2.INF, Vector2.ZERO, false, [dist, spd, who, 0.0, -1.0])


## 한 번 재생하는 그림은 SheetBatch 가 한꺼번에 그려요 (렉 줄이기: 노드를 따로 만들지 않아요)
static func play(parent: Node, id: String, p: Vector2, w: float, life_s: float = 0.5, rot: float = 0.0, sy: float = 1.0, alpha: float = 1.0, a0: int = 0, a1: int = N - 1, low: bool = false) -> void:
	var tx := DB.tex(PATH % id)
	if tx == null:
		return
	if Net.send_ok():   # 멀티: 다른 사람 화면에도 같은 그림
		Net.fx("sheet", [id, p, w, life_s, rot, sy, alpha, a0, a1, low])
	if skip():
		return
	# 효과 층(20) 안: 바닥 그림은 캐릭터(0) 아래 · 나머지도 보스 경고 장판(-4)보다 아래
	var hit := life_s <= PACE_MAX and not id.begins_with("glad_great_")   # 대검 평타 자국은 그림이 이미 2번째 칸에서 가장 커요
	SheetBatch.on(parent, -24 if low else -5).add(tx, p, w, life_s, rot, sy, alpha, a0, a1, Vector2.INF, Vector2.ZERO, hit)


## 쌍검이 베는 자국: 자세와 같은 모양으로 (평타 · 섬광 찌르기 · 칼춤 · 천검난무가 같이 써요)
## kind 0 두 줄 찌르기 · 1 교차해 내려 긋기 (X) · 2 위에서 아래로 사선 · 3 가로로 길게 · at 가운데 · a 보는 방향 · k 크기
static func dual(parent: Node, kind: int, at: Vector2, a: float, k := 1.0) -> void:
	var lf := -1.0 if cos(a) < 0.0 else 1.0   # 왼쪽을 볼 때는 그림이 뒤집혀서 반대로
	match kind:
		0: play(parent, "glad_dual_basic", at, 96.0 * k, 0.25, a, lf, 0.95)
		1: play(parent, "glad_dual_cross", at, 104.0 * k, 0.28, 0.0, 1.0, 0.95, 1, 7)   # 돌리지 않아요 (대각선에서 + 모양이 돼서). 어느 쪽을 봐도 위에서 X자로
		2:   # 머리 위에서 앞 아래로 몸을 감싸는 곡선. b 는 곡선이 볼록한 쪽
			var diag: bool = absf(sin(a * 2.0)) > 0.7071   # 대각선을 볼 때는 그 방향 그대로, 상하좌우일 때는 비스듬하게 (어느 쪽이든 사선으로 보여요)
			var b: float = a if diag else a - PI / 4.0 * lf
			play(parent, "glad_dual_slash", at, 108.0 * k, 0.26, b + PI * 0.75 * lf, -lf, 0.95)
		_: play(parent, "glad_great_basic_cone", at, 112.0 * k, 0.22, a, 0.36 * lf, 0.95, 1, 7)


## 대검이 베는 자국: 자세 그림의 칼끝이 지나가는 길대로 그린 그림 (도구: pose/sweep.js). 그림이 없으면 false
## foot 발밑 가운데 · c 몇 번째 동작인지. 왼쪽은 오른쪽 그림을 뒤집어 써요. 위쪽을 벨 때는 칼이 몸 너머로 지나가니 캐릭터 뒤에 그려요
## 방향 0 오른쪽 · 1 오른쪽 아래 · 2 아래 · 3 왼쪽 아래 · 4 왼쪽 · 5 왼쪽 위 · 6 위 · 7 오른쪽 위 → [그림, 그림 가운데 높이]
const SWEEP := [["sd", -45], ["df", -38], ["dn", -35], ["df", -38], ["sd", -45], ["ub", -52], ["up", -55], ["ub", -52]]
static func sweep(parent: Node, foot: Vector2, a: float, c: int) -> bool:
	var d := posmod(int(round(a / (PI / 4.0))), 8)
	var id := "glad_great_%s%d" % [SWEEP[d][0], clampi(c, 0, 2)]
	if not has(id):
		return false
	var fl := d >= 3 and d <= 5   # 반 바퀴 돌리고 위아래를 뒤집으면 좌우만 뒤집혀요
	play(parent, id, foot + Vector2(0, SWEEP[d][1]), 170.0, 0.27, PI if fl else 0.0, -1.0 if fl else 1.0, 1.0, 0, N - 1, d >= 5)
	return true


## 바바리안 도끼 평타: 도끼날이 지나가는 길 그대로 (도구: pose/sweep_barb.js). c 짝수 = 머리 위에서 내려찍기 · 홀수 = 옆으로 크게 휘두르기
static func axe(parent: Node, foot: Vector2, a: float, c: int) -> bool:
	var d := posmod(int(round(a / (PI / 4.0))), 8)
	var id := "barb_%s_%s" % ["chop" if posmod(c, 2) == 0 else "swing", SWEEP[d][0]]
	if not has(id):
		return false
	var fl := d >= 3 and d <= 5
	play(parent, id, foot + Vector2(0, SWEEP[d][1]), 170.0, 0.24, PI if fl else 0.0, -1.0 if fl else 1.0, 1.0, 1, N - 1, d >= 5)
	return true


## 바바리안 쪼개기: 땅이 갈라지는 자리가 도끼날이 닿은 곳에 오게. 그림은 오른쪽을 보고 그려져서 왼쪽은 뒤집어요
## 앞뒤를 볼 때는 옆으로 휜 궤적이 어색해서 좁고 길게. 돌무더기가 도끼와 몸을 가리지 않게 캐릭터 뒤에 그려요
const CLEAVE := [[54, -4], [44, 12], [0, 26], [-44, 12], [-54, -4], [-48, -34], [0, -62], [48, -34]]   # 방향마다 도끼날이 닿는 곳 (발밑 기준)
static func cleave(parent: Node, foot: Vector2, a: float) -> void:
	var d := posmod(int(round(a / (PI / 4.0))), 8)
	var fl := d >= 3 and d <= 5
	var up := d == 2 or d == 6
	var w := 165.0 if up else 240.0   # 실제로 맞는 거리(170)의 90% 넘게 닿게
	var sy := 1.3 if up else 0.9
	var c := foot + Vector2(CLEAVE[d][0], CLEAVE[d][1]) - Vector2(0.053 * w * (-1.0 if fl else 1.0), 0.258 * w * sy)
	play(parent, "barb_cleave", c, w, 0.42, PI if fl else 0.0, -sy if fl else sy, 1.0, 2, N - 1, true)


## 쌍검 1타: 검 하나가 찌를 때마다 한 줄씩. at 칼끝 자리 · a 찌르는 방향 · second 두 번째 검(조금 더 길고 세게)
static func stab(parent: Node, at: Vector2, a: float, second: bool) -> void:
	var lf := (-1.0 if cos(a) < 0.0 else 1.0) * (-1.0 if second else 1.0)   # 두 번째는 위아래를 뒤집어 다르게 보여요
	var w := 92.0 if second else 80.0
	play(parent, "glad_dual_stab", at + Vector2.from_angle(a) * w * 0.14, w, 0.22 if second else 0.17, a, lf * (1.6 if second else 1.35), 1.0)


## 상태이상 표시: 몬스터·영웅 그림이 매 프레임 불러요 (켜진 것만). 반복 그림을 발밑·몸·머리 위에 그려요
## feet: 발 위치(y) · top: 머리 높이 · r: 몸 반지름 · st: {burn, poison, ice, shock, stun, discord} 중 켜진 것 true
const ST_FOOT := [["burn", "st_burn", 3.0], ["poison", "st_poison", 3.0], ["ice", "st_ice", 2.8]]
static func status_draw(c: CanvasItem, t: float, feet: float, top: float, r: float, st: Dictionary) -> void:
	for f in ST_FOOT:   # 발밑: 불길·독 웅덩이·얼음 (아래 끝을 발에 맞춰요)
		if st.get(f[0], false):
			var tx := DB.tex(PATH % f[1])
			if tx:
				var w: float = r * float(f[2])
				var h := w * tx.get_height() / (tx.get_width() / float(N))
				c.draw_set_transform(Vector2(0, feet - h * 0.42))
				draw_loop(c, tx, t, 10.0, w)
	if st.get("shock", false):   # 감전: 몸을 감싸는 번개
		var tx := DB.tex(PATH % "st_shock")
		if tx:
			c.draw_set_transform(Vector2(0, feet - top * 0.5))
			draw_loop(c, tx, t, 14.0, r * 3.4)
	var hy := feet - top - 6.0
	if st.get("stun", false):   # 기절: 머리 위 도는 별
		var tx := DB.tex(PATH % "st_stun")
		if tx:
			var w := clampf(r * 2.6, 40.0, 110.0)
			c.draw_set_transform(Vector2(0, hy))
			draw_loop(c, tx, t, 10.0, w)
			hy -= w * 0.3
	if st.get("discord", false):   # 바드 불협 스택: 머리 위 일그러진 음표
		var tx := DB.tex(PATH % "st_discord")
		if tx:
			c.draw_set_transform(Vector2(0, hy - 14.0))
			draw_loop(c, tx, t, 10.0, 34.0)
	c.draw_set_transform(Vector2.ZERO)


## 반복 재생 한 칸 그리기 (투사체용): from 칸부터 N-1 칸까지 돌아요
static func draw_loop(c: CanvasItem, tx: Texture2D, time_s: float, fps: float, w: float, from: int = 0, hk := 1.0) -> void:
	var fw := tx.get_width() / float(N)
	var fh := float(tx.get_height())
	var i := from + int(time_s * fps) % (N - from)
	var h := w * fh / fw * hk
	c.draw_texture_rect_region(tx, Rect2(-w / 2, -h / 2, w, h), Rect2(i * fw, 0, fw, fh))


func _process(dt: float) -> void:
	t += dt
	if base != Vector2.INF:
		var sp = get_parent().get("sprite")
		if sp is HeroSprite:
			position = base + (sp as HeroSprite).shift
	if loop_fps > 0:
		if life >= 0 and t >= life:
			queue_free()
			return
		queue_redraw()
		return
	if mv_a != Vector2.INF:
		position = mv_a.lerp(mv_b, minf(1.0, t / life))
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fw := tex.get_width() / float(N)
	var fh := float(tex.get_height())
	var i := (int(t * loop_fps) % N) if loop_fps > 0 else mini(f1, f0 + int(t / life * (f1 - f0 + 1)))
	var h := wpx * fh / fw
	draw_texture_rect_region(tex, Rect2(-wpx / 2, -h / 2, wpx, h), Rect2(i * fw, 0, fw, fh))
