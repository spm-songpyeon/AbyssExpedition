extends RefCounted
## 영웅 자세 고르기 (검투사 말고 나머지 영웅). hero_sprite.gd 의 _pose() 가 불러요.
## 자세 그림은 data/h2meta.json 의 <이름>.v2.act (tools/sprite/act_make.js 로 만들어요).
## class_name 을 쓰면 PC판 뼈대가 바뀌어서 preload 로만 써요.

## 스킬 → 자세 순서 [[끝나는 시각, 자세, 움직임], …]
## 움직임: w 뒤로 당기기 · h 앞으로 확 나가며 때리기 · k 쏘고 밀리기 · K 크게 밀리기 · u 위로 뻗기 · s 가만히
##         q 땅에 쿵 (납작해졌다 펴짐) · f 둥둥 떠오르기 · 3 세 번 튕기기 · r 부르르 떨기 · t 잔상 남기며 돌진 · j 뛰어오르기
const SK := {
	# 추적자
	"trk_rain": [[0.36, "sky", "3"]],
	"trk_pierce": [[0.12, "draw", "w"], [0.4, "loose", "K"]],
	"trk_snare": [[0.05, "draw", "w"], [0.32, "loose", "k"]],
	"trk_focus": [[0.65, "bless", "u"]],
	"trk_volley": [[0.65, "bless", "u"]],
	"trk_roll": [[0.07, "roll1", "t"], [0.2, "roll2", "t"], [0.36, "roll3", "q"]],
	# 저격수
	"sni_aim": [[0.15, "aim", "w"], [0.5, "kick", "K"], [0.62, "aim", "s"]],
	"mag_bullet": [[0.15, "aim", "w"], [0.5, "kick", "K"], [0.62, "aim", "s"]],
	"sni_cloak": [[0.45, "cloak", "u"]],
	"sni_mine": [[0.32, "toss", "h"]],
	"mag_mine": [[0.32, "toss", "h"]],
	"mag_turret": [[0.36, "throw", "h"]],
	"mag_carpet": [[0.75, "radio", "s"]],
	"sni_bomb": [[0.75, "radio", "s"]],
	# 원소술사
	"ele_fire": [[0.05, "hold", "w"], [0.34, "push", "h"]],
	"ele_chain": [[0.05, "hold", "w"], [0.36, "push", "h"]],
	"ele_frost": [[0.05, "rise", "u"], [0.42, "land", "q"]],
	"ele_meteor": [[0.12, "hold", "w"], [0.85, "rise", "f"], [1.2, "land", "q"]],
	"arc_missile": [[0.05, "hold", "w"], [0.28, "push", "h"]],
	"arc_shield": [[0.45, "calm", "u"]],
	"arc_crush": [[0.5, "sword", "h"]],
	"arc_overflow": [[0.75, "calm", "f"]],
	# 강령술사
	"nec_breath": [[0.05, "pull", "w"], [0.34, "push", "h"]],
	"nec_rot": [[0.05, "pull", "w"], [0.34, "push", "h"]],
	"nec_lances": [[0.05, "pull", "w"], [0.45, "push", "h"]],
	"nec_bone": [[0.45, "lift", "u"]],
	"nec_skel": [[0.4, "lift", "u"]],
	"nec_rite": [[0.5, "lift", "u"]],
	"nec_banshee": [[0.6, "lift", "u"]],
	"nec_hell": [[0.65, "lift", "u"]],
	# 성직자
	"pri_heal": [[0.45, "lift", "u"]],
	"pri_shield": [[0.45, "lift", "u"]],
	"pri_save": [[0.8, "pray", "s"]],
	"pri_pray": [[1.0, "pray", "s"]],
	"jdg_spear": [[0.05, "lift", "w"], [0.36, "push", "h"]],
	"jdg_brand": [[0.45, "lift", "u"]],
	"jdg_purge": [[0.45, "lift", "u"]],
	"jdg_wrath": [[0.7, "lift", "u"]],
	# 바바리안
	"barb_cleave": [[0.05, "up", "w"], [0.42, "down", "q"]],
	"barb_thirst": [[0.5, "roar", "r"]],
	"barb_leap": [[0.3, "up", "j"], [0.62, "down", "q"]],
	"barb_whirl": [[0.8, "spin", "o"]],
	"axe_boom": [[0.05, "wind", "w"], [0.36, "throw", "h"]],
	"axe_storm": [[0.05, "wind", "w"], [0.25, "throw", "h"], [0.31, "wind", "w"], [0.5, "throw", "h"]],
	# 건슬링거 (핸드캐논은 자세가 두 장뿐이라 섬광탄은 겨누기로)
	"gun_spray": [[0.04, "aim", "w"], [0.13, "kick", "k"], [0.2, "aim", "s"], [0.38, "kick", "k"]],
	"gun_shell": [[0.03, "aim", "w"], [0.42, "kick", "k"]],
	"gun_recoil": [[0.45, "kick", "K"]],
	"gun_flash": [[0.32, "flash", "h"]],
	"gun_cannon": [[0.05, "aim", "w"], [0.6, "kick", "K"]],
	"gun_roll": [[0.07, "roll1", "t"], [0.2, "roll2", "t"], [0.36, "roll3", "q"]],
	"gun_barrage": [[0.5, "wide", "o"]],
	# 성기사
	"pal_throw": [[0.45, "palm", "h"]],
	"pal_taunt_h": [[0.55, "shout", "u"]],
	"pal_taunt_g": [[0.55, "shout", "u"]],
	"pal_bash_h": [[0.27, "charge", "t"], [0.45, "charge", "q"]],
	"pal_bash": [[0.27, "charge", "t"], [0.45, "charge", "q"]],
	"pal_judge_h": [[0.75, "plant", "q"]],
	"pal_judge_g": [[0.75, "plant", "q"]],
	"pal_flail": [[0.05, "up", "w"], [0.42, "down", "q"]],
	# 바드: 연주 둘을 번갈아
	"bard_vigor": [[0.16, "p1", "s"], [0.36, "p2", "u"], [0.6, "p1", "s"]],
	"bard_chord": [[0.16, "p2", "s"], [0.36, "p1", "u"], [0.6, "p2", "s"]],
	"bard_slow": [[0.16, "p1", "s"], [0.36, "p2", "u"], [0.6, "p1", "s"]],
	"dis_tune": [[0.16, "p1", "s"], [0.36, "p2", "u"], [0.6, "p1", "s"]],
	"dis_chord": [[0.05, "p1", "s"], [0.36, "p2", "u"]],
	"bard_sonic": [[0.05, "p1", "s"], [0.36, "p2", "u"]],
	"bard_choir": [[1.6, "fly", "f"]],
	"dis_finale": [[1.5, "fly", "f"], [1.85, "p2", "u"]],
}
## 시전 준비 자세 (스킬이 나가기 전 시전시간 동안 뒤로 당기며 버텨요). 없으면 첫 자세 그대로
const WIND := {"trk_rain": "draw", "trk_pierce": "draw", "trk_snare": "draw", "sni_aim": "aim", "mag_bullet": "aim", "arc_crush": "hold", "ele_frost": "hold",
	"nec_skel": "pull", "nec_rite": "pull", "nec_banshee": "pull", "nec_hell": "pull", "barb_whirl": "swing", "gun_flash": "aim", "gun_barrage": "aim",
	"pal_throw": "up", "pal_judge_h": "up", "pal_judge_g": "up", "bard_vigor": "p2", "bard_chord": "p1", "bard_slow": "p2", "dis_tune": "p2", "bard_choir": "p1"}
## 이 시각이 지나면 걷기 시작할 때 자세를 바로 풀어요 (없으면 0.2초). 떠 있거나 돌진하는 동안은 걸어도 자세를 지켜요
const FREE := {"trk_pierce": 0.24, "trk_roll": 0.22, "gun_roll": 0.22, "sni_aim": 0.3, "mag_bullet": 0.3, "ele_meteor": 0.9, "barb_leap": 0.42,
	"pal_bash": 0.3, "pal_bash_h": 0.3, "dis_finale": 1.52, "bard_choir": 1.6, "trk_focus": 0.4, "trk_volley": 0.4, "gun_cannon": 0.3,
	"arc_overflow": 0.5, "pri_pray": 0.4, "pri_save": 0.4, "gun_recoil": 0.32, "axe_storm": 0.5, "barb_whirl": 0.8, "gun_barrage": 0.5, "arc_crush": 0.3}
## 이 동안은 기본 공격 자세가 끼어들지 않아요 (공격은 그대로 나가요). 없으면 0.22초
const LOCK := {"trk_focus": 0.5, "trk_volley": 0.5, "ele_meteor": 1.0, "dis_finale": 1.7, "bard_choir": 1.4, "barb_leap": 0.5, "sni_aim": 0.4, "mag_bullet": 0.4,
	"pri_pray": 0.7, "pri_save": 0.6, "arc_overflow": 0.6, "pal_judge_h": 0.5, "pal_judge_g": 0.5, "gun_cannon": 0.35, "gun_recoil": 0.35, "arc_crush": 0.4, "axe_storm": 0.5,
	"trk_pierce": 0.3, "trk_roll": 0.3, "gun_roll": 0.3, "sni_bomb": 0.5, "mag_carpet": 0.5}
## 도는 스킬: 몸에 이 버프가 있는 동안 자세가 계속 돌아요 [버프, 자세, 1초에 몇 칸]. 다른 사람 화면은 초로
const LOOP := {"barb_whirl": ["whirl", "spin", 20.0, 4.0], "gun_barrage": ["barrage", "wide", 8.0, 3.0]}
## 어비스 원정 새 캐릭터의 스킬 몸짓 (무기마다). 원래 영웅 표(SK·WIND)보다 먼저 봐요. 여기 없는 무기·스킬은 원래 표 그대로
## 스킬 → [시전 동안 [[끝나는 비율, 자세, 움직임]…], 나간 뒤 [[끝나는 시각, 자세, 움직임]…], 걸으면 풀리기 시작하는 시각]
## 저격총: 총을 세워 들고 낮게 버텨 겨눔 → 총이 튕겨 섬 / 무전기로 부르고 하늘로 신호 / 무릎 꿇고 지뢰 던지기 / 두 손으로 상자 던지기 (놓는 순간 손을 펴고 toss·throw → 반쯤 쥠 toss2·throw2) / 웅크렸다 망토 두르기
const ME := {"sniper": {
	"sni_aim": [[[0.34, "ready", "s"], [1.0, "brace", "w"]], [[0.05, "brace", "s"], [0.2, "up", "K"], [0.4, "back", "s"], [0.56, "ready", "s"]], 0.3],
	"mag_bullet": [[[0.34, "ready", "s"], [1.0, "brace", "w"]], [[0.05, "brace", "s"], [0.2, "up", "K"], [0.4, "back", "s"], [0.56, "ready", "s"]], 0.3],
	"sni_bomb": [[[1.0, "radio", "s"]], [[0.16, "sky", "k"], [0.42, "sky2", "s"], [0.58, "ready", "s"]], 0.3],
	"mag_carpet": [[[1.0, "radio", "s"]], [[0.16, "sky", "k"], [0.42, "sky2", "s"], [0.58, "ready", "s"]], 0.3],
	"sni_mine": [[[1.0, "toss0", "w"]], [[0.34, "toss", "h"], [0.42, "toss2", "H"], [0.52, "duck", "s"]], 0.22],
	"mag_mine": [[[1.0, "toss0", "w"]], [[0.34, "toss", "h"], [0.42, "toss2", "H"], [0.52, "duck", "s"]], 0.22],
	"mag_turret": [[[1.0, "box", "w"]], [[0.4, "throw", "h"], [0.5, "throw2", "H"]], 0.22],
	"sni_cloak": [[], [[0.07, "duck", "s"], [0.16, "arms", "s"], [0.52, "cloak", "u"]], 0.34],
}}
## 기본 공격 [준비, 때린 순간, 그다음(없으면 바로 서기)], 움직임. 두 벌이면 무작위로
const ATK := {
	"trk": [["draw", "loose", "", "k"]],
	"sni": [["aim", "kick", "aim", "k"]],
	"ele": [["hold", "push", "", "h"]],
	"nec": [["pull", "push", "", "h"]],
	"pri": [["lift", "push", "", "h"]],
	"barb": [["up", "down", "", "h"], ["swing", "spin", "", "h"]],
	"barb_axe": [["wind", "throw", "", "h"]],
	"pal": [["up", "down", "", "h"]],
	"bard": [["p1", "p2", "", "s"], ["p2", "p1", "", "s"]],
	"gun": [["aim", "kick", "aim", "k"]],
}


## 스킬 자세가 끼어드는 기본 공격보다 먼저인가
static func busy(s: HeroSprite) -> bool:
	return s._sk_key != "" and s._t - s._sk_t0 - s.wind < float(LOCK.get(s.sid, 0.22))


static func pose(s: HeroSprite) -> Dictionary:
	var d := s._dir8(s.face)
	var o := s.get_parent()
	var bf = o.get("buff") if o != null else null
	if s._sk_key != "":
		var st := s._t - s._sk_t0 - s.wind
		var L: Array = SK.get(s.sid, [])
		var M: Array = (ME.get(s.me_wep, {}) as Dictionary).get(s.sid, [])   # 새 캐릭터 몸짓
		if not M.is_empty():
			L = M[1]
			var c0 := 0.0
			for q in M[0]:
				var c1 := float(q[0]) * s.wind
				if st + s.wind < c1:
					return _move(str(q[2]), str(q[1]), d, st + s.wind - c0, c1 - c0)
				c0 = c1
		elif st < 0.0 and not L.is_empty():   # 시전 준비
			var wn := str(WIND.get(s.sid, L[0][1]))
			if not s._act.has(wn):
				wn = "aim"
			if s._act.has(wn):
				return _move("w", wn, d, st + s.wind, s.wind)
		elif s.wind > 0.0 and not L.is_empty() and L.size() > 1 and float(L[0][0]) <= 0.15:   # 첫 준비 자세는 이미 보여 줬어요 → 나가는 자세부터
			st += float(L[0][0])
		if s.sid == "dis_finale" and s.slam > 0.0:   # 연주가 짧아지면 떠 있는 시간도 짧게
			st = st / s.slam * 1.5 if st < s.slam else st - s.slam + 1.5
		var lp: Array = LOOP.get(s.sid, [])
		if not lp.is_empty() and s.remote and st < float(lp[3]):   # 다른 사람 화면
			return _spin(s, lp, st)
		if not L.is_empty() and st < float(L[-1][0]) and not (s.moving and st > float(M[2] if not M.is_empty() else FREE.get(s.sid, 0.2))):
			if not lp.is_empty():
				return _spin(s, lp, st)
			var a := 0.0
			for q in L:
				if st < float(q[0]):
					var nm: String = q[1]
					if not s._act.has(nm):   # 핸드캐논에는 없는 자세
						nm = "aim"
						if not s._act.has(nm):
							break
					nm = _recoil(nm, d, st - a, float(q[0]) - a, s.me_wep not in ["", "cannon"])
					return _move(str(q[2]), nm, d, st - a, float(q[0]) - a)
				a = q[0]
		s._sk_key = ""
	if bf is Dictionary:   # 내 회오리·탄막: 버프가 끝날 때까지
		for id in LOOP:
			var lp2: Array = LOOP[id]
			if (bf as Dictionary).has(lp2[0]) and s._act.has(lp2[1]):
				return _spin(s, lp2, s._t)
	if s._atk_end:
		return {}
	if s._act.has("N3"):   # 어비스 원정 새 캐릭터가 휘두르는 무기
		return s.me_swing()
	# 기본 공격: 나가는 순간은 0.55
	var ad := s._t - s._atk_t0
	var k := ad / s._atk_dur
	var af := ad - s._atk_dur * 0.55
	var A: Array = ATK.get(s.hero + "_" + s.nbr, ATK.get(s.hero, []))
	if A.is_empty():
		s._atk_end = true
		return {}
	var c: Array = A[maxi(0, s.combo) % A.size()]
	var rest := str(c[2]) != ""
	if af < 0.0:
		return _move("w", c[0], d, ad, s._atk_dur * 0.55)
	if af < (0.13 if rest else 0.2) and (k < 1.0 or not s.moving):
		return _move(c[3], _recoil(c[1], d, af, 0.2, s.me_wep not in ["", "cannon"]), d, af, 0.2)
	if rest and af < 0.42 and not s.moving:
		return {"n": c[2], "d": d, "gh": 0.2}
	s._atk_end = true
	return {}


## 총 반동 그림은 총구가 하늘로 들려 있어요. 쏘는 순간에는 겨눈 자세 그대로 밀리고, 그다음에 총구가 들려요
## 아래쪽 세 방향은 총구가 적과 반대로 들려서 겨눈 자세로만 밀려요 (me: 새 캐릭터 그림은 모든 방향에서 바르게 들려서 그대로. 핸드 캐논만은 원래 영웅과 같은 자세라 같은 규칙)
static func _recoil(n: String, d: int, t: float, u: float, me := false) -> String:
	return "aim" if n == "kick" and ((d in [1, 2, 3] and not me) or t < minf(0.07, u * 0.4)) else n


## 자세 하나가 보이는 동안의 작은 움직임 (t 지난 시간 · u 이 자세의 길이)
static func _move(m: String, n: String, d: int, t: float, u: float) -> Dictionary:
	var p := {"n": n, "d": d, "gh": 0.35}
	var e := clampf(t / 0.12, 0.0, 1.0)   # 0.12초 동안 튀어나왔다가 자리 잡기
	var b := 1.0 - e
	match m:
		"w":
			var q := 1.0 - pow(1.0 - clampf(t / maxf(0.05, u), 0.0, 1.0), 2.0)
			p.fwd = -4.0 * q
			p.sy = 1.0 - 0.03 * q
		"h":
			var go := minf(1.0, t / 0.04)
			p.fwd = 9.0 * go * (1.0 - 0.8 * smoothstep(0.1, 0.3, t))
			p.sx = 1.0 + 0.06 * b
			p.sy = 1.0 - 0.06 * b
		"H":   # h 에 이어서 (0.18초부터)
			p.fwd = 9.0 * (1.0 - 0.8 * smoothstep(0.1, 0.3, t + 0.18))
		"k":
			p.fwd = -6.0 * (1.0 - smoothstep(0.02, 0.18, t))
			p.sx = 1.0 - 0.03 * b
		"K":
			p.fwd = -13.0 * minf(1.0, t / 0.03) * (1.0 - smoothstep(0.12, 0.34, t))
			p.sx = 1.0 + 0.05 * b
			p.sy = 1.0 - 0.05 * b
		"u":
			p.sy = 1.0 + 0.06 * sin(e * PI) - 0.05 * (1.0 - minf(1.0, t / 0.04))
			p.sx = 1.0 - 0.03 * sin(e * PI)
		"q":
			p.sx = 1.0 + 0.13 * b
			p.sy = 1.0 - 0.17 * b
		"f":   # 떠올라 둥둥 → 끝나기 직전에 내려와요
			p.hop = 24.0 * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(u - 0.09, u, t)) + 2.0 * sin(t * 6.0)
			p.hop = maxf(0.0, p.hop)
		"3":
			var z := fmod(t, 0.12) / 0.12
			p.sy = 1.0 - 0.06 * (1.0 - z)
			p.sx = 1.0 + 0.03 * (1.0 - z)
		"r":
			p.fwd = 1.6 * sin(t * 75.0) * (1.0 - t / u)
			p.sx = 1.0 + 0.05 * sin(minf(1.0, t / 0.2) * PI)
			p.sy = 1.0 + 0.05 * sin(minf(1.0, t / 0.2) * PI)
		"t":
			p.tr = true
		"j":
			p.hop = 78.0 * sin(clampf(t / u, 0.0, 1.0) * PI)
			p.tr = true
	return p


static func _spin(s: HeroSprite, lp: Array, t: float) -> Dictionary:
	return {"n": lp[1], "d": int(t * float(lp[2])) % 8, "gh": 0.45}
