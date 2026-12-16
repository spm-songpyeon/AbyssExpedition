class_name PickFx
## 증강·축복 카드 고르기 연출을 고르는 곳.
## 연출 하나 = scripts/pick_fx/<이름>.gd 파일 하나 (extends Node). 아래 함수 5개를 가지면 돼요:
##
##   1. 고르기 전  intro(cards: Array, tint: Color)
##        창이 뜰 때 한 번. cards = 카드(Button) 목록, 왼쪽부터. tint = 증강 파랑 / 축복 금색.
##        카드는 크기 고정 칸(Control) 안에 들어 있어서 position·scale·rotation·modulate 를 마음대로 바꿔도 돼요.
##        (끝나면 position 은 Vector2.ZERO, scale 은 Vector2.ONE, rotation 0, modulate 흰색으로 돌아와야 해요)
##   2. 고를 때    hover(card: Control, on: bool, tint: Color)
##        마우스가 카드에 올라가면 on=true, 나가면 false.
##   3. 고르고 난 후 outro(chosen: Control, others: Array, tint: Color, target: Vector2, done: Callable)
##        카드를 누른 순간. target = 화면에서 영웅이 있는 곳. 연출이 끝나면 꼭 done.call() 을 한 번 불러요
##        (그때 창이 닫히고 게임이 다시 움직여요).
##      after(player: Node2D, tint: Color, title: String)
##        창이 닫힌 뒤 게임 화면에서 영웅에게 붙는 연출. title = 고른 증강·축복 이름.
##        player 의 자식으로 Node2D 를 붙여서 그리면 영웅을 따라다녀요. 다 끝나면 스스로 지워요(queue_free).
##   skip()
##        연출 도중에 플레이어가 클릭하면 불려요. 바로 끝 모습으로 가고, outro 중이었다면 done 도 바로 불러요.
##
## 지킬 것: 창이 뜨는 연출 0.5초 안, 고른 뒤 연출 0.6초 안 (증강은 한 판에 여러 번 떠요).
##   혼자 할 때는 게임이 멈춘 채로 연출해요 → 트윈은 카드(=멈춰도 움직이는 노드)에서 만들면 돼요.
##   멀티는 게임이 안 멈춰요 → after 는 영웅을 가리지 않게 가볍게.

const NAMES := [["claude", "클로드"], ["gemini", "제미나이"], ["gpt", "GPT"]]
static var cur := 0   # 비교용으로 고른 연출 (창 아래 버튼으로 바꿔요)


## 파일이 있는 연출 번호들
static func available() -> Array:
	var out := []
	for i in NAMES.size():
		if ResourceLoader.exists("res://scripts/pick_fx/%s.gd" % NAMES[i][0]):
			out.append(i)
	return out


static func label() -> String:
	return "연출: %s" % NAMES[cur][1]


static func next() -> void:
	var av := available()
	if av.is_empty():
		return
	var k := av.find(cur)
	cur = av[(k + 1) % av.size()]


static func make() -> Node:
	if not ResourceLoader.exists("res://scripts/pick_fx/%s.gd" % NAMES[cur][0]):
		cur = 0
	var n: Node = (load("res://scripts/pick_fx/%s.gd" % NAMES[cur][0]) as GDScript).new()
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	return n
