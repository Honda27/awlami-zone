extends Node
# السيرفر السلطوي — بيحسب الحركة بنفسه وبيبعت اللي اتغيّر بس.
# مش بيعرف حاجة عن player.gd ولا character.gd: بيشتغل على أجسام نيتوورك بسيطة،
# واللي بيوصّل الطبقة باللعبة بعدين بيتعمل من بره (المرحلة ١).

const Snapshot = preload("res://net/snapshot.gd")
const SNAP_EPS_SQ := 0.0004   # ٢ سم — أقل من كده مش تغيير يستاهل يتبعت

var host: Node
var bodies: Dictionary = {}
var inputs: Dictionary = {}
var slots: Dictionary = {}
var last_sent: Dictionary = {}
var next_slot := 1
var last_seq: Dictionary = {}
var tick := 0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_join)
	multiplayer.peer_disconnected.connect(_on_leave)
	# الأرض بتتبني بعد فريم عشان المشهد الرئيسي يبقى موجود (الطبقة بتتولد قبل اللعبة)
	call_deferred("_make_floor")
	print("NET server listening udp=", host.PORT, " max=", host.MAX_PLAYERS)

# 27-12 (المرحلة ١): السيرفر بيشتغل على خريطة اللعبة الحقيقية مش أرض مستوية.
# height_at + التصادم الحقيقي (مباني/شجر) + نفس سرعة اللاعب.
func game() -> Node:
	var g := get_tree().current_scene
	if g == null or not g.has_method("height_at"):
		return null
	return g

func _make_floor() -> void:
	# لو اللعبة موجودة عندها أرضها؛ الأرض المستوية دي للمشروع المستقل بس.
	var g := game()
	if g != null:
		print("NET server uses game terrain=", g.name)
		return
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)

func _on_join(id: int) -> void:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	body.add_child(shape)
	var g := game()
	if g != null:
		var gp: Vector3 = g.random_ground_point(Vector2.ZERO, 60.0)
		body.position = Vector3(gp.x, g.height_at(gp.x, gp.z) + 1.2, gp.z)
	else:
		body.position = Vector3(randf_range(-10, 10), 1.1, randf_range(-10, 10))
	add_child(body)
	bodies[id] = body
	inputs[id] = Vector2.ZERO
	last_seq[id] = 0
	slots[id] = next_slot
	last_sent[id] = {}
	next_slot += 1
	host.send_welcome(id, slots[id])
	print("NET join id=", id, " slot=", slots[id], " total=", bodies.size())

func _on_leave(id: int) -> void:
	if not bodies.has(id):
		return
	var s: int = slots[id]
	bodies[id].queue_free()
	bodies.erase(id)
	inputs.erase(id)
	slots.erase(id)
	last_sent.erase(id)
	host.send_left(s)
	print("NET leave id=", id, " slot=", s, " total=", bodies.size())

func set_input(id: int, dir: Vector2, seq: int = 0) -> void:
	# متثقش في اللاعب
	if not inputs.has(id) or not dir.is_finite():
		return
	# 27-12: المدخل القديم اللي وصل متأخر بيتجاهل — الترتيب بيتحفظ في الشبكة.
	if seq > 0 and seq <= int(last_seq.get(id, 0)):
		return
	if seq > 0:
		last_seq[id] = seq
	inputs[id] = dir.limit_length(1.0)

func _physics_process(delta: float) -> void:
	if bodies.is_empty():
		return
	tick += 1
	for id: int in bodies:
		var body: CharacterBody3D = bodies[id]
		var dir: Vector2 = inputs[id]
		body.velocity.x = dir.x * host.SPEED
		body.velocity.z = dir.y * host.SPEED
		body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - 9.8 * delta
		body.move_and_slide()
		var g := game()
		if g != null:
			var gy: float = g.height_at(body.position.x, body.position.z)
			if body.position.y < gy + 0.9:
				body.position.y = gy + 0.9
				body.velocity.y = 0.0
	# 27-12: تصحيح لكل لاعب: موقعه السلطوي + آخر رقم مدخل اتنفذ.
		host.send_ack(id, body.position, int(last_seq.get(id, 0)))
	_broadcast()

func _broadcast() -> void:
	var keyframe: bool = tick % host.KEYFRAME_TICKS == 0
	var radius: float = host.INTEREST_RADIUS
	var r2 := radius * radius
	for id: int in bodies:
		var me: Vector3 = bodies[id].position
		var prev: Dictionary = last_sent[id]
		var full: bool = keyframe or prev.is_empty()
		var entries: Array = []
		var fresh: Dictionary = {}
		for other: int in bodies:
			var p: Vector3 = bodies[other].position
			if radius > 0.0 and other != id and me.distance_squared_to(p) > r2:
				continue
			var s: int = slots[other]
			if full or not prev.has(s) or prev[s].distance_squared_to(p) > SNAP_EPS_SQ:
				entries.append([s, p])
				fresh[s] = p
		if entries.is_empty():
			continue
		if full:
			last_sent[id] = fresh
		else:
			for s in fresh:
				prev[s] = fresh[s]
		host.send_snapshot(id, Snapshot.encode(entries), tick, full)
