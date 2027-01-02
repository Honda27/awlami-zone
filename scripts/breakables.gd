extends Node3D
# ٢٩-١٢: تكسير — أمر مهند: «تكسير». الجسم الصحيح بيتشال ويتحوّل شظايا RigidBody3D
# بنفس السرعة المتجهة + انتشار، والعدد بيتقاس (قد إيه جسم بيزيد المشهد بعد الكسر).

@export var fragments_per_prop := 6
@export var fragment_lifetime_s := 6.0
@export var min_impact_speed := 6.0

var broken := 0
var fragments_spawned := 0
var peak_fragments := 0
var _frags: Array = []


func try_break(prop: Node3D, impact_speed: float, inherited_velocity: Vector3 = Vector3.ZERO) -> int:
	if impact_speed < min_impact_speed:
		return 0
	if not is_instance_valid(prop) or prop.is_queued_for_deletion():
		return 0
	var origin: Vector3 = prop.global_position
	var made := 0
	for i in fragments_per_prop:
		var f := RigidBody3D.new()
		f.mass = 0.6
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new(); sh.size = Vector3(0.18, 0.18, 0.18)
		col.shape = sh
		f.add_child(col)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.18, 0.18, 0.18)
		mi.mesh = bm
		f.add_child(mi)
		f.position = origin + Vector3(randf_range(-0.2, 0.2), randf_range(0.0, 0.35), randf_range(-0.2, 0.2))
		add_child(f)
		f.linear_velocity = inherited_velocity * 0.35 + Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 4.0), randf_range(-2.5, 2.5))
		f.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		_frags.append(f)
		made += 1
		get_tree().create_timer(fragment_lifetime_s).timeout.connect(func():
			if is_instance_valid(f):
				f.queue_free())
	prop.queue_free()
	broken += 1
	fragments_spawned += made
	peak_fragments = maxi(peak_fragments, _frags.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion()).size())
	return made


func report() -> String:
	return "BREAKABLES broken=%d fragments=%d per_prop=%d peak=%d" % [
		broken, fragments_spawned, fragments_per_prop, peak_fragments]
