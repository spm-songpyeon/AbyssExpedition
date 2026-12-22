class_name EnemySprite
extends Node2D
## 8방향 몬스터 시트 (art/enemies/*8.png: 가로로 8칸, 0 = 오른쪽부터 시계 방향)

var kind := ""
var face := 0.0
var moving := false
var attacking := false
var hurt := 0.0
var radius := 16.0
var big := 1.0
var drop := 0.0             # 뛰어내리는 동안: 아래 바닥까지 남은 높이 (그림자가 바닥에 붙게)
var lift := 0.0:            # 땅에서 떠 있는 높이 (scripts/height.gd). 그림자는 땅에 남아요
	set(v):
		lift = v
		position.y = -v
var col := Color.GRAY
var col2 := Color.WHITE

var _t := 0.0
var _cfg: Dictionary = {}
var _tex: Texture2D


func setup(k: String, def: Dictionary) -> void:
	kind = k
	radius = float(def.get("r", 16))
	col = Color.html(str(def.get("col", "#777777")))
	col2 = Color.html(str(def.get("c2", "#aaaaaa")))
	_cfg = DB.enemy_sprites.get(k, {})
	if not _cfg.is_empty():
		_tex = DB.tex(str(_cfg["src"]))
	_t = randf() * 6.0


func _enter_tree() -> void:
	material = HeroSprite.outline_mat()


func top() -> float:
	if _tex:
		return _tex.get_height() * float(_cfg.get("sc", 1.0)) * big * 0.92 - radius * 0.55
	return radius * 2.2


func _process(dt: float) -> void:
	_t += dt
	hurt = maxf(0.0, hurt - dt)
	queue_redraw()


func _draw() -> void:
	_draw_main()
	var e := get_parent()
	if e is Enemy and not e.dead and kind != "dummy":   # 상태이상 표시 (sheet_fx.gd status_draw)
		var st := {}
		if e.stun > 0.0: st["stun"] = true
		if e.slow > 0.0: st["ice"] = true
		if e.bleed_t > 0.0: st["burn"] = true
		if e.dis > 0: st["discord"] = true
		if int(e.get_meta("shock_ms", 0)) > Time.get_ticks_msec(): st["shock"] = true
		if not st.is_empty():
			SheetFX.status_draw(self, _t, radius * 0.55, top(), radius, st)


func _draw_main() -> void:
	var feet := radius * 0.55
	if kind == "dummy":
		_draw_dummy(feet)
		return
	if kind == "iprison":
		_draw_jail()
		return
	if _tex == null:
		draw_set_transform(Vector2(0, feet), 0, Vector2(1, 0.36))
		draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		draw_circle(Vector2(0, -radius * 0.4), radius, col if hurt <= 0.04 else col.lightened(0.6))
		draw_circle(Vector2(cos(face) * radius * 0.5, -radius * 0.5), radius * 0.25, col2)
		return
	var lk = get_parent().get("_link")
	if lk != null and is_instance_valid(lk) and not lk.dead:   # 무적의: 지켜 주는 동료에게 선
		var to: Vector2 = (lk.position - get_parent().position) / scale
		draw_line(Vector2(0, -radius * 0.6), to + Vector2(0, -radius * 0.6), Color(1, 0.95, 0.6, 0.55 + 0.25 * sin(_t * 6.0)), 2.0)
	if float(get_parent().get("esh")) > 0:   # 보호막 고리
		draw_arc(Vector2(0, -radius * 0.4), radius + 12, 0, TAU, 32, Color(0.75, 0.86, 1, 0.85), 2.5)
	var nf := int(_cfg.get("n", 8))
	var sc := float(_cfg.get("sc", 1.0)) * big
	var fw := float(_tex.get_width()) / nf
	var fh := float(_tex.get_height())
	var d := 0 if nf == 1 else (int(round(face / (PI / 4.0))) % 8 + 8) % 8
	# 그림자
	var sw := fw * sc * float(_cfg.get("shw", 0.36))
	var hg = get_parent().get("hang")
	if hg != null and float(hg) > 0.0:   # 벽에 매달린 거미: 벽 위에서 내려온 거미줄
		draw_line(Vector2(0, -radius), Vector2(0, -(122.0 - lift) / scale.y), Color(0.92, 0.9, 0.84, 0.75), 1.5)
	if lift < 40.0:   # 벽에 붙어 있을 때는 그림자가 없어요
		draw_set_transform(Vector2(0, feet - 1 + (lift + drop) / scale.y), 0, Vector2(1, 0.36) * (1.0 - lift / 60.0))
		draw_circle(Vector2.ZERO, sw * 1.05, Color(0, 0, 0, 0.45))
		draw_circle(Vector2.ZERO, sw * 0.6, Color(0, 0, 0, 0.3))
	var sx := 1.0
	var sy := 1.0
	if moving and not _cfg.has("still"):
		sx += sin(_t * 18) * 0.02
		sy -= sin(_t * 18) * 0.02
	if attacking:
		sx += 0.06
		sy += 0.05
	var jx := 0.0
	if hurt > 0.0:   # 맞으면 움찔: 좌우로 흔들리고 살짝 눌려요 (모든 사람 화면에서)
		var hk := minf(1.0, hurt / 0.12)
		jx = sin(_t * 70.0) * 2.5 * hk
		sx += 0.07 * hk
		sy -= 0.07 * hk
	draw_set_transform(Vector2(jx, feet), 0, Vector2(sx, sy))
	var mod := Color.WHITE
	if hurt > 0.04:
		mod = Color(2, 2, 2)   # 테두리 표시(4 이상)와 겹치지 않게 4 아래로
	if _cfg.has("glow"):
		var g: Array = _cfg["glow"]
		var gc := Color(g[0], g[1], g[2], float(g[3]) * 0.35)
		draw_texture_rect_region(_tex, Rect2(-fw * sc / 2 - 2, -fh * sc - 2, fw * sc + 4, fh * sc + 4), Rect2(d * fw, 0, fw, fh), gc)
	HeroSprite.stamp(self, _tex, Rect2(-fw * sc / 2, -fh * sc, fw * sc, fh * sc), Rect2(d * fw, 0, fw, fh))
	draw_texture_rect_region(_tex, Rect2(-fw * sc / 2, -fh * sc, fw * sc, fh * sc), Rect2(d * fw, 0, fw, fh), mod)
	draw_set_transform(Vector2.ZERO)


## 훈련용 짚인형: 나무 기둥 + 가로대 + 짚 몸통 (맞으면 살짝 흔들림)
func _draw_dummy(feet: float) -> void:
	draw_set_transform(Vector2(0, feet), 0, Vector2(1, 0.36))
	draw_circle(Vector2.ZERO, 16, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2(sin(_t * 40) * 2 if hurt > 0 else 0.0, 0))
	var wood := Color(0.42, 0.29, 0.17)
	var straw := col if hurt <= 0.04 else col.lightened(0.4)
	draw_rect(Rect2(-3, -44, 6, 44 + feet), wood)
	draw_rect(Rect2(-20, -34, 40, 5), wood)
	draw_rect(Rect2(-11, -40, 22, 26), straw)
	draw_rect(Rect2(-11, -40, 22, 4), col2)
	draw_rect(Rect2(-11, -24, 22, 3), col2)
	draw_circle(Vector2(0, -50), 9, straw)
	draw_circle(Vector2(-3, -51), 1.5, Color(0.2, 0.15, 0.1))
	draw_circle(Vector2(3, -51), 1.5, Color(0.2, 0.15, 0.1))
	draw_set_transform(Vector2.ZERO)


## 얼음 감옥: 얼음 기둥 + 남은 초
func _draw_jail() -> void:
	var r := radius
	var c := Color(0.62, 0.85, 1, 0.55) if hurt <= 0.04 else Color(0.9, 0.97, 1, 0.75)
	draw_colored_polygon(PackedVector2Array([Vector2(-r, 6), Vector2(-r, -r * 1.6), Vector2(0, -r * 2.4), Vector2(r, -r * 1.6), Vector2(r, 6)]), c)
	draw_polyline(PackedVector2Array([Vector2(-r, 6), Vector2(-r, -r * 1.6), Vector2(0, -r * 2.4), Vector2(r, -r * 1.6), Vector2(r, 6), Vector2(-r, 6)]), Color(0.91, 0.97, 1), 2.0)
	draw_rect(Rect2(-r * 0.6, -r * 2, 5, r * 1.8), Color(1, 1, 1, 0.5))
	var jt: float = get_parent().get("jail_t")
	if jt > 0:
		draw_string(ThemeDB.fallback_font, Vector2(-8, -r * 2.9), str(ceili(jt)), HORIZONTAL_ALIGNMENT_CENTER, 16, 18, Color.WHITE)
