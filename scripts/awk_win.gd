extends RefCounted
## 각성 창: 에피소드 3·5 어려움을 완수하면 룬 보상 창 다음에 떠요 (meta.gd _awk_reward 가 정한 것을 보여 줘요)
## 고를 것이 있으면 카드 둘 가운데 하나를 고르고 확인. 고르기 전에 나가도 사라지지 않고 룬 창의 각성 탭에서 고를 수 있어요
const PINK := Color(1, 0.62, 0.84)
const Fit := preload("res://scripts/phone_fit.gd")


static func has() -> bool:
	var a: Dictionary = Meta.last_awk
	return not a.is_empty() and (not (a.got as Array).is_empty() or int(a.pick) > 0)


## h = hud, cb = 닫은 뒤 할 일
static func open(h, cb: Callable) -> void:
	var a: Dictionary = Meta.last_awk
	Meta.last_awk = {}
	var pick := int(a.pick)
	h._rune_mode = true
	h._rune_cb = cb
	for c in h._boon_box.get_children():
		c.queue_free()
	h._boon_box.add_child(_txt(h.font, "각성", 34, PINK))
	var ep: Dictionary = DB.episodes[clampi(Game.ep, 0, DB.episodes.size() - 1)]
	var say := "%s · %s 완수" % [ep.get("n", ""), DB.diff[Game.diff].n]
	if pick > 0:
		say += " — 각성 룬 하나를 고르고 확인을 누르세요. 다시 완수하면 나머지도 얻습니다."
	var sub := _txt(h.font_r, say, 16, Color(0.85, 0.8, 0.75))
	Fit.wrap_tall(sub, 420)
	h._boon_box.add_child(sub)
	var row := Fit.flip(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	h._boon_box.add_child(row)
	var cards: Array = []
	if pick > 0:
		for id in Meta.awk_list(Game.hero, Game.build):
			if Meta.rune_lv(id) > 0:
				continue
			var b := _card(h, id, pick, false)
			b.pressed.connect(func(): h._pick_card("awk", b, str(Meta.rune_def(id).n), func():
				Meta.awk_pick(id, Game.hero, Game.build)
				Sfx.play("bless", null, -4.0)
				h.log_msg("각성: %s Lv : %d" % [Meta.rune_def(id).n, pick], PINK)
				h.close_runes()))
			row.add_child(b)
			cards.append(b)
		h._pick_open("awk", h._boon_box, cards)
	else:
		for g in a.got:
			row.add_child(_card(h, str(g.id), int(g.lv), bool(g.up)))
			h.log_msg("각성: %s Lv : %d" % [Meta.rune_def(str(g.id)).n, int(g.lv)], PINK)
		var ok: Button = h._btn("확인", func():
			if not h._pick_wait("awk"):
				h.close_runes())
		ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ok.custom_minimum_size = Vector2(200, 46)
		h._boon_box.add_child(ok)
		h._pk["awk"] = {"t": h.PICK_LOCK, "ok": ok, "btn": ok, "act": h.close_runes, "cards": []}
	Sfx.play("altar", null, -4.0)
	h._boon.visible = true
	Net.pause(h.get_tree(), true)


## 각성 룬 카드: 그림 · 이름 · Lv · 효과. Lv : 2 면 새 효과를 따로 보여 줘요
static func _card(h, id: String, lv: int, up: bool) -> Button:
	var r := Meta.rune_def(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	Fit.msize(b, Vector2(340, 372), Vector2(430, 330))
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.15, 0.09, 0.15, 0.98) if st != "hover" else Color(0.22, 0.13, 0.21, 0.98)
		sb.border_color = PINK if st != "hover" else Color(1, 0.85, 0.45)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, sb)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 14
	v.offset_bottom = -12
	v.add_theme_constant_override("separation", 6)
	b.add_child(v)
	v.add_child(_txt(h.font, "각성 룬 · " + Meta.rune_who(r), 14, PINK))
	var ic := TextureRect.new()
	ic.texture = DB.tex("res://art/runes/%s.png" % id)
	ic.custom_minimum_size = Vector2(72, 72)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(ic)
	v.add_child(_txt(h.font, str(r.n), 22, Color(1, 0.84, 0.45)))
	v.add_child(_txt(h.font, "Lv : 1 → Lv : 2" if up else "Lv : %d" % lv, 20, PINK))
	if not up:
		v.add_child(_wrap(h.font_r, Meta.awk_txt(id, maxi(1, Meta.rune_lv(id))), 14, Color(0.9, 0.86, 0.82)))
	if lv >= 2:
		v.add_child(_txt(h.font, "새 효과", 14, Color(0.6, 0.95, 0.65)))
		v.add_child(_wrap(h.font, str(r.two), 15 if up else 14, Color.WHITE))
	if up:
		v.add_child(_wrap(h.font_r, "이제 어비스 포인트로 +5까지 강화할 수 있습니다", 13, Color(0.75, 0.7, 0.75)))
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _txt(f: Font, s: String, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


static func _wrap(f: Font, s: String, sz: int, c: Color) -> Label:
	var l := _txt(f, s, sz, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l
