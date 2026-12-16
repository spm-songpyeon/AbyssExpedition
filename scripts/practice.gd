class_name Practice
extends RefCounted
## 테스트 서버 (밸런스 시험용, LoL 연습 모드 같은 도구)
## 켜지는 조건: 실행 파일 이름에 "테스트" 또는 "test" 가 들어 있거나, 실행할 때 -- --practice 를 붙이면.
##   예) "심연의 원정대 테스트서버.exe"  → 처음부터 테스트 서버로 켜져요.
## 테스트 서버에서는: 아무것도 저장하지 않아요 · 모든 에피소드가 열려 있어요 · 용병을 어디서나 고용해요
##   · 화면 왼쪽 "연습 도구 (F1)" 창(scripts/practice_panel.gd)에서 이동·상점·돈·레벨·증강·축복·전투·속도·초기화를 해요.

static var _on := -1
static var god := false     # 무적
static var nocd := false    # 재사용 대기 없음
static var infmp := false   # 마나 무한
static var shown := true    # 창 열림 (장면이 바뀌어도 유지)
static var tab := "이동"    # 연습 도구에서 보던 탭


static func on() -> bool:
	if _on < 0:
		var exe := OS.get_executable_path().get_file().to_lower()
		_on = 1 if (exe.contains("테스트") or exe.contains("test") or OS.get_cmdline_user_args().has("--practice") or OS.get_cmdline_args().has("--practice")) else 0
	return _on == 1


## 시험 스크립트에서 켜기
static func force(v: bool) -> void:
	_on = 1 if v else 0



## 연습 도구 창 만들기 (월드에 붙여요)
static func panel() -> CanvasLayer:
	return (load("res://scripts/practice_panel.gd") as GDScript).new()
