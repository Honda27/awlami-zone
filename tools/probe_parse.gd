extends SceneTree
func _init() -> void:
	for p in ["res://scripts/hud.gd", "res://scripts/character.gd", "res://scripts/main.gd", "res://scripts/player.gd"]:
		var s = load(p)
		print("PARSE path=", p, " ok=", s != null)
	quit(0)
