extends Node3D
# لاعب شبكي بسيط: الماستر بيحرّكه، والباقي بيستقبل الحركة من فوتون.
var _n := 0
func _process(_d):
	_n += 1
	if _n % 30 == 0:
		print("PLAYER_POS node=", name, " pos=", snappedf(position.x, 0.01), ",", snappedf(position.y, 0.01), ",", snappedf(position.z, 0.01), " parent=", get_parent().name)
