extends Node
## 첫 자동 로드 (project.godot 의 [autoload] 맨 위): PC판 자동 업데이트로 받아 둔 묶음을 exe 데이터 위에 덮어 읽어요.
## 이 파일보다 먼저 읽히는 게 없어서, 여기서 붙인 묶음의 코드·그림·소리가 게임 전체에 쓰여요.
##
## ⚠ 이 파일은 되도록 바꾸지 마세요. 이 파일 자체는 늘 exe 에 든 옛 것으로 돌아가요.
##   (바꾸면 '뼈대(core)'가 달라져서, 이미 깔린 exe 는 자동 업데이트 대신 "exe 를 새로 받아 주세요"로 바뀌어요)
## 다른 스크립트를 부르지 않아요 (부르면 그 스크립트가 옛 것으로 먼저 읽혀 굳어 버려요).
## 결과는 Engine 의 "abyss_packs" 에 적어 두고, scripts/packs.gd · updater.gd 가 읽어요.


func _init() -> void:
	var info := {"on": false, "exe": {}, "running": {}, "log": []}
	Engine.set_meta("abyss_packs", info)
	if OS.has_feature("editor") or OS.has_feature("web") or not OS.has_feature("pc"):
		return
	info.on = true
	var exe := _json("res://data/packs.json")
	info.exe = exe
	info.running = exe
	var d := OS.get_environment("AE_UPDATE_DIR")
	if d == "":
		d = "user://update"
	var st := _json(d.path_join("state.json"))
	var act: Dictionary = st.get("active", {})
	if act.is_empty() or int(act.get("seq", 0)) <= int(exe.get("seq", 0)):
		return   # 받아 둔 게 없거나 exe 가 더 새 판
	if str(act.get("core", "")) != str(exe.get("core", "")):
		info.log.append("뼈대가 달라 받아 둔 판을 못 써요 → exe 판으로")
		return
	var files: Dictionary = st.get("files", {})
	var use := []
	for k in ["code", "audio", "art"]:
		var h := str(act.get("hash", {}).get(k, ""))
		if h == str(exe.get("hash", {}).get(k, "")):
			continue
		if not files.has(h) or not FileAccess.file_exists(str(files[h])):
			info.log.append("받아 둔 %s 묶음이 없어요 → exe 판으로" % k)
			return
		use.append([k, str(files[h])])
	for u in use:
		var ok := ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(u[1]), true)
		info.log.append("%s 묶음 붙이기: %s" % [u[0], ok])
		if not ok:
			return
	if act.has("version"):
		ProjectSettings.set_setting("application/config/version", str(act.version))
	info.running = act


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	return j if j is Dictionary else {}
