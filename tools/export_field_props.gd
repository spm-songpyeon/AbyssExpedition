extends "res://tools/field_tiles3.gd"
## 시안(field_tiles3)의 막별 소품 그림을 게임용 PNG로 저장해요. 그림 1px = 월드 2px (게임에서 2배로 깔아요).
## godot --headless --path . --script res://tools/export_field_props.gd   (끝나면 --import 한 번)

const OUT := "res://art/field/"


func _initialize() -> void:
	var ts := themes3()
	th = ts[0]
	_save("cave", {"stalag_a": stalag(0), "stalag_b": stalag(1), "gshroom": gshroom(), "eggs": eggs2(),
		"bones": bones(), "cocoon": cocoon(), "bigweb": bigweb(), "pcrys": pcrys()})
	th = ts[1]
	_save("castle", {"pillar": pillar(false), "pillar_broken": pillar(true), "rubble": rubble(), "candle": candle(),
		"bones": bones(), "statue": statue(), "throne": throne()})
	th = ts[2]
	_save("hell", {"spikes": spikes(), "skulls": skulls(), "brazier": brazier()})
	th = ts[3]
	_save("desert", {"bones": bones(), "obelisk": obelisk(), "dune": dune(), "pot": pot(), "buried_pillar": buried_pillar()})
	th = ts[4]
	_save("ice", {"crystal": crystal(0), "crystal_b": crystal(1), "snowrock": snowrock(), "ice_pillar": ice_pillar(), "hearth": hearth()})
	print("저장: ", OUT)
	quit()


func _save(key: String, imgs: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + key))
	for n in imgs:
		var im: Image = imgs[n]
		im.save_png(ProjectSettings.globalize_path("%s%s/%s.png" % [OUT, key, n]))
