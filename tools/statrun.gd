extends SceneTree

func _init():
	var Ch = load("res://scripts/character.gd")
	print("STAT_SPEEDS ", JSON.stringify(Ch.SPEEDS), " SPRINT ", Ch.SPRINT_SPEED, " RECOIL_STANCE ", JSON.stringify(Ch.RECOIL_STANCE))
	var c = Ch.new()
	var out = {}
	for k in Ch.WEAPONS.keys():
		out[k] = [snappedf(c.damage_at(k, 10.0), 1.0), snappedf(c.damage_at(k, 36.0), 1.0), snappedf(c.damage_at(k, 50.0), 1.0), snappedf(c.damage_at(k, 100.0), 1.0), snappedf(c.damage_at(k, 200.0), 1.0)]
	print("STAT_DMG ", JSON.stringify(out))
	c.free()
	quit()
