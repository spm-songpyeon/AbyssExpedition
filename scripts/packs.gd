class_name Packs
extends RefCounted
## PC판 자동 업데이트: 게임 데이터를 세 묶음(code·audio·art)으로 나눠, 바뀐 묶음만 받아요.
##
## exe 안에는 그 판의 전체 데이터가 들어 있고, res://data/packs.json 에
##   빌드 번호(seq) · 판 이름(version) · 뼈대 지문(core) · 묶음별 지문(hash) 이 적혀 있어요.
## 서버(웹판 저장소의 pc/manifest.json)에 더 새 판이 있으면 지문이 다른 묶음만 받아 둬요 (user://update),
## 다시 켜면 첫 자동 로드 scripts/boot.gd 가 받아 둔 묶음을 exe 데이터 위에 덮어 읽어요.
## 뼈대(core = project.godot 설정·클래스 목록·boot.gd)가 바뀐 판은 덮어 쓸 수 없어서 "exe 를 새로 받아 주세요"로 알려요.
## 받다가 실패하거나 인터넷이 없으면 가진 판 그대로 켜져요.
## 빌드: node tools/pack/build_pc.js

const MANIFEST := "https://spm-songpyeon.github.io/AbyssExpedition-Godot-Web/pc/"
const KINDS := ["code", "audio", "art"]

static var restarting := false


static func info() -> Dictionary:
	return Engine.get_meta("abyss_packs", {"on": false, "exe": {}, "running": {}, "log": []})


static func on() -> bool:
	return bool(info().get("on", false))


static func exe_base() -> Dictionary:
	return info().get("exe", {})


static func running() -> Dictionary:
	return info().get("running", {})


## 업데이트 파일 폴더 (시험할 때는 AE_UPDATE_DIR 로 바꿔요)
static func dir() -> String:
	var d := OS.get_environment("AE_UPDATE_DIR")
	return d if d != "" else "user://update"


static func url() -> String:
	var u := OS.get_environment("AE_UPDATE_URL")
	return u if u != "" else MANIFEST


static func _say(t: String) -> void:
	print("[업데이트] ", t)
	if OS.get_environment("AE_UPDATE_DIR") != "":   # 시험할 때만 기록 파일을 남겨요
		var p := dir().path_join("boot.log")
		DirAccess.make_dir_recursive_absolute(dir())
		var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line("%d %s" % [OS.get_process_id(), t])


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	return j if j is Dictionary else {}


static func state() -> Dictionary:
	return _json(dir().path_join("state.json"))


static func save_state(st: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dir())
	var f := FileAccess.open(dir().path_join("state.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st))


## 받은 판으로 바꿔 켜요 (exe 를 다시 켜면 boot.gd 가 받아 둔 묶음을 붙여요). 실행 옵션은 그대로 넘겨요
static func restart() -> void:
	if OS.has_feature("mobile"):   # 휴대폰 앱은 스스로 다시 켤 수 없어요: 끄기만 하고, 다시 열면 새 판이에요
		restarting = true
		Engine.get_main_loop().quit()
		return
	var args := Array(OS.get_cmdline_args())
	var ua := Array(OS.get_cmdline_user_args())
	if not ua.is_empty():
		args.append("--")
		args.append_array(ua)
	OS.create_process(OS.get_executable_path(), args)
	restarting = true
	Engine.get_main_loop().quit()
