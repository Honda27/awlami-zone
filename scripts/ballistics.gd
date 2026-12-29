extends Node3D
# ٢٩-١٢: رصاص بالستيك + ارتداد — أمر مهند: «رصاص بالستيك · ارتداد».
# الرصاصة RigidBody3D حقيقية (مش hitscan) عشان الارتداد يطلع من محرك الفيزياء نفسه،
# والعدادات بتطبع من الأحداث: عدد اللمسات وعدد الارتدادات وأقصى سرعة بعد اللمس.

const BULLET_RADIUS := 0.045
const BULLET_MASS := 0.012

@export var bounce := 0.7          # معامل الارتداد (بلستيك: عالي)
@export var friction := 0.25
@export var max_bounces := 3
@export var lifetime_s := 4.0

var fired := 0
var bounces := 0
var max_bounce_speed := 0.0
var _live: Array = []


func fire(origin: Vector3, dir: Vector3, speed: float, parent: Node = null) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = BULLET_MASS
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 4
	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new(); sh.radius = BULLET_RADIUS
	col.shape = sh
	b.add_child(col)
	var pm := PhysicsMaterial.new()
	pm.bounce = bounce
	pm.friction = friction
	b.physics_material_override = pm
	b.position = origin
	(parent if parent != null else self).add_child(b)
	b.linear_velocity = dir.normalized() * speed
	b.body_entered.connect(_on_hit.bind(b))
	_live.append(b)
	fired += 1
	get_tree().create_timer(lifetime_s).timeout.connect(func():
		if is_instance_valid(b):
			b.queue_free())
	return b


func _on_hit(_other: Node, b: RigidBody3D) -> void:
	if not is_instance_valid(b):
		return
	var sp := b.linear_velocity.length()
	if sp > 0.5:
		bounces += 1
		max_bounce_speed = maxf(max_bounce_speed, sp)


func report() -> String:
	return "BALLISTICS fired=%d bounces=%d max_bounce_speed=%.1f bounce=%.2f" % [
		fired, bounces, max_bounce_speed, bounce]
