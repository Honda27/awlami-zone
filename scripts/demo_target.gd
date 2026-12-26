extends StaticBody3D
# 22-12: هدف تجريبي — بياخد ضرر من مسار الطلق الحقيقي (character.try_fire) وبيقع لما يموت
var hp := 100.0
var dead := false
var stance := 0
var avatar: Node3D
var base_pos := Vector3.ZERO
var base_yaw := 0.0
var fall := -1.0


func setup(a: Node3D) -> void:
	avatar = a
	base_pos = a.global_position
	base_yaw = a.rotation.y


func take_damage(amount: float, _attacker = null, _ignore_armor := false, head := false) -> void:
	if dead:
		return
	hp -= amount
	print("TARGET hit dmg=", snappedf(amount, 0.1), " hp=", snappedf(maxf(hp, 0.0), 0.1), " head=", head)
	if hp <= 0.0:
		dead = true
		fall = 0.0
		print("TARGET dead hp=0")


func _process(delta: float) -> void:
	if avatar == null or fall < 0.0 or fall >= 1.0:
		return
	fall = minf(1.0, fall + delta * 1.9)
	var k: float = fall * fall
	var b := Basis(Vector3.UP, base_yaw) * Basis(Vector3.RIGHT, -PI * 0.5 * k)
	avatar.global_transform = Transform3D(b, base_pos)
	# 22-12: الجسم بيتحط على الأرض بقياس أدنى نقطة في المجسم — مش بتقدير
	var lowest := 1e9
	for mi in avatar.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm.mesh == null or not mm.is_visible_in_tree():
			continue
		var box: AABB = mm.global_transform * mm.get_aabb()
		lowest = minf(lowest, box.position.y)
	if lowest < 1e8:
		avatar.global_position.y += base_pos.y - lowest
