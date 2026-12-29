extends Node
# Autoload باسم Combat، تحت Net في القايمة. السيرفر (أو الأوفلاين) هو الحَكَم

signal shot(shooter: int, weapon: String, from: Vector3, ends: PackedVector3Array)
signal my_state(hp: int, armor: int, ammo: int, reserve: int, weapon: String, reloading: bool)
signal hit_confirmed(damage: int, head: bool)
signal killed(victim: int, killer: int, weapon: String, head: bool)

# ضرر، ضرر الراس (مضاعف)، طلقة كل كام ثانية، خزنة، احتياطي، تعمير، مدى، بداية ضعف الضرر، انتشار، خرطوش، أوتوماتيك
const WEAPONS := {
	"rifle":   {"dmg": 28, "head": 2.0, "rate": 0.11, "mag": 30, "reserve": 120, "reload": 2.2, "range": 250.0, "falloff": 60.0, "spread": 0.012, "pellets": 1, "auto": true},
	"smg":     {"dmg": 20, "head": 1.6, "rate": 0.075, "mag": 35, "reserve": 175, "reload": 1.9, "range": 120.0, "falloff": 30.0, "spread": 0.025, "pellets": 1, "auto": true},
	"sniper":  {"dmg": 85, "head": 2.5, "rate": 1.4, "mag": 5, "reserve": 25, "reload": 3.0, "range": 600.0, "falloff": 400.0, "spread": 0.001, "pellets": 1, "auto": false},
	"shotgun": {"dmg": 12, "head": 1.5, "rate": 0.8, "mag": 6, "reserve": 30, "reload": 2.8, "range": 45.0, "falloff": 10.0, "spread": 0.06, "pellets": 9, "auto": false},
	"pistol":  {"dmg": 24, "head": 1.8, "rate": 0.18, "mag": 15, "reserve": 60, "reload": 1.4, "range": 90.0, "falloff": 25.0, "spread": 0.018, "pellets": 1, "auto": false},
	# 27-12: باقي اللعبة (player/rig/net) بتسمّي البندقية "ar" — لازم الاسمين يشتغلوا هنا.
	"ar":      {"dmg": 28, "head": 2.0, "rate": 0.11, "mag": 30, "reserve": 120, "reload": 2.2, "range": 250.0, "falloff": 60.0, "spread": 0.012, "pellets": 1, "auto": true},
}
# ٢٩-١٢: جدول الأسلحة في اللعبة هو Character.WEAPONS (٨ بنادق). الجدول اللي فوق
# ده ٦ أنواع قديمة — أي سلاح جديد (akm/m416/mutant…) كان بيوقع اللعبة عند أول ضربة.
const CHAR_WEAPONS := preload("res://scripts/character.gd").WEAPONS
static var _wmerged := {}

static func wspec(kind: String) -> Dictionary:
	if _wmerged.is_empty():
		for _k in WEAPONS:
			_wmerged[_k] = WEAPONS[_k]
		for _k2 in CHAR_WEAPONS:
			_wmerged[_k2] = CHAR_WEAPONS[_k2]
	return _wmerged.get(kind, {})

const MAX_REWIND_SEC := 0.4
const MAX_ORIGIN_ERROR := 3.5

@export var world_mask := 1        # طبقة تصادم الأرض والمباني
@export var feet_offset := 0.0     # 0 لو مركز الجسم عند الرجلين، -0.9 لو في النص
@export var eye_height := 1.6

var stats := {}
var offline := {}
var history := {}
var next_offline_bot := -1
var local_tick := 0

func _ready() -> void:
	print("WEAPONS src=Character count=", CHAR_WEAPONS.size(), " merged=", wspec("akm").size() > 0)
	process_physics_priority = -1  # قبل Net

# ---------- تسجيل ----------
func register_local(body: Node3D) -> void:
	offline[1] = body

func register_bot(body: CharacterBody3D) -> int:
	if Net.is_online():
		Net.add_bot(body)
	else:
		offline[next_offline_bot] = body
		next_offline_bot -= 1
	return id_of(body)

func id_of(body: Node) -> int:
	var all := _targets()
	for id: int in all:
		if is_instance_valid(all[id]) and all[id] == body:
			return id
	return 0

func reset() -> void:
	stats.clear()
	history.clear()
	offline.clear()
	next_offline_bot = -1

func my_id() -> int:
	return multiplayer.get_unique_id()

func _targets() -> Dictionary:
	return Net.bodies if Net.is_online() else offline

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _stats(id: int) -> Dictionary:
	if not stats.has(id):
		stats[id] = {"hp": 100, "armor": 0, "weapon": "rifle", "ammo": 30, "reserve": 120, "next": 0.0, "reload_end": 0.0}
	return stats[id]

func is_alive(id: int) -> bool:
	return _stats(id).hp > 0

# ---------- أوامر من اللاعب ----------
func fire(from: Vector3, dir: Vector3) -> void:
	if multiplayer.is_server():
		_server_fire(my_id(), from, dir, -1.0)
	else:
		request_fire.rpc_id(1, from, dir, Net.render_tick)

func reload() -> void:
	if multiplayer.is_server():
		_server_reload(my_id())
	else:
		request_reload.rpc_id(1)

func switch_weapon(weapon: String) -> void:
	if multiplayer.is_server():
		give_weapon(my_id(), weapon)
	else:
		request_weapon.rpc_id(1, weapon)

# البوتات (على السيرفر أو أوفلاين)
func bot_fire(id: int, from: Vector3, dir: Vector3) -> void:
	if multiplayer.is_server():
		if _stats(id).ammo <= 0:
			_server_reload(id)
		_server_fire(id, from, dir, -1.0)

@rpc("any_peer", "call_remote", "reliable", 3)
func request_fire(from: Vector3, dir: Vector3, view_tick: float) -> void:
	if multiplayer.is_server():
		_server_fire(multiplayer.get_remote_sender_id(), from, dir, view_tick)

@rpc("any_peer", "call_remote", "reliable", 3)
func request_reload() -> void:
	if multiplayer.is_server():
		_server_reload(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable", 3)
func request_weapon(weapon: String) -> void:
	# مؤقتاً أي سلاح مسموح. لما تعمل لوت: اتأكد إن اللاعب معاه
	if multiplayer.is_server():
		give_weapon(multiplayer.get_remote_sender_id(), weapon)

# ---------- السيرفر ----------
func give_weapon(id: int, weapon: String) -> void:
	if wspec(weapon).is_empty() or not is_alive(id):
		return
	var s := _stats(id)
	if s.weapon == weapon:
		return
	# كل سلاح يحتفظ بذخيرته
	s["saved_" + s.weapon] = [s.ammo, s.reserve]
	var _ws: Dictionary = wspec(weapon)
	var saved: Array = s.get("saved_" + weapon, [int(_ws.get("mag", 30)), int(_ws.get("reserve", 90))])
	s.weapon = weapon
	s.ammo = saved[0]
	s.reserve = saved[1]
	s.reload_end = 0.0
	s.next = _now() + 0.4
	_send_state(id)

func _server_reload(id: int) -> void:
	var s := _stats(id)
	var w: Dictionary = wspec(str(s.weapon))
	if s.hp <= 0 or s.reload_end > 0.0 or s.ammo >= w.mag or s.reserve <= 0:
		return
	s.reload_end = _now() + w.reload
	_send_state(id)

func _server_fire(id: int, from: Vector3, dir: Vector3, view_tick: float) -> void:
	var all := _targets()
	if not all.has(id) or not is_instance_valid(all[id]) or not is_alive(id):
		return
	if not from.is_finite() or not dir.is_finite() or dir.length_squared() < 0.5:
		return
	var s := _stats(id)
	var w: Dictionary = wspec(str(s.weapon))
	var now := _now()
	if s.reload_end > 0.0 or s.ammo <= 0 or s.next > now + 0.05:
		return
	var shooter: Node3D = all[id]
	if from.distance_to(shooter.global_position + Vector3.UP * (feet_offset + eye_height)) > MAX_ORIGIN_ERROR:
		return
	s.next = maxf(s.next, now - 0.1) + w.rate
	s.ammo -= 1
	dir = dir.normalized()

	var exclude: Array[RID] = []
	for other: int in all:
		if is_instance_valid(all[other]) and all[other] is CollisionObject3D:
			exclude.append(all[other].get_rid())
	var space := shooter.get_world_3d().direct_space_state
	var ends := PackedVector3Array()
	var damage := {}
	var heads := {}
	for pellet in int(w.pellets):
		var d := _spread(dir, w.spread)
		var end: Vector3 = from + d * w.range
		# الحيطة توقف الرصاصة
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, world_mask, exclude))
		if wall:
			end = wall.position
		var victim := 0
		var best := from.distance_to(end)
		var head := false
		for other: int in all:
			if other == id or not is_instance_valid(all[other]) or not is_alive(other):
				continue
			var feet := _rewound(other, view_tick) + Vector3.UP * feet_offset
			var head_hit := Geometry3D.segment_intersects_sphere(from, end, feet + Vector3.UP * 1.65, 0.2)
			var point := Vector3.ZERO
			var is_head := not head_hit.is_empty()
			if is_head:
				point = head_hit[0]
			else:
				var near := Geometry3D.get_closest_points_between_segments(from, end, feet + Vector3.UP * 0.35, feet + Vector3.UP * 1.35)
				if near[0].distance_to(near[1]) > 0.38:
					continue
				point = near[0]
			var dist := from.distance_to(point)
			if dist < best:
				best = dist
				victim = other
				head = is_head
		if victim != 0:
			end = from + d * best
			var fade := clampf(inverse_lerp(w.falloff, w.range, best), 0.0, 1.0)
			var amount: float = w.dmg * lerpf(1.0, 0.5, fade) * (w.head if head else 1.0)
			damage[victim] = damage.get(victim, 0.0) + amount
			heads[victim] = heads.get(victim, false) or head
		ends.append(end)

	_broadcast_shot(id, s.weapon, from, ends)
	_send_state(id)
	for victim: int in damage:
		_apply_damage(victim, id, roundi(damage[victim]), s.weapon, heads[victim])

func _spread(dir: Vector3, amount: float) -> Vector3:
	var right := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var up := right.cross(dir)
	return (dir + right * randfn(0.0, amount) + up * randfn(0.0, amount)).normalized()

# مكان الهدف زي ما اللاعب كان شايفه
func _rewound(id: int, view_tick: float) -> Vector3:
	var body: Node3D = _targets()[id]
	var h: Array = history.get(id, [])
	if view_tick < 0.0 or h.is_empty():
		return body.global_position
	var t := maxf(view_tick, Net.tick - MAX_REWIND_SEC * Engine.physics_ticks_per_second)
	for i in range(h.size() - 1, 0, -1):
		if h[i - 1][0] <= t:
			var k := clampf((t - h[i - 1][0]) / float(h[i][0] - h[i - 1][0]), 0.0, 1.0)
			return h[i - 1][1].lerp(h[i][1], k)
	return h[0][1]

# الدرع ياخد نص الضرر. نادِها كمان من الزون بـ attacker = 0
func _apply_damage(victim: int, attacker: int, amount: int, weapon: String, head: bool) -> void:
	var s := _stats(victim)
	if s.hp <= 0:
		return
	var absorbed := mini(s.armor, amount / 2) if attacker != 0 else 0
	s.armor -= absorbed
	s.hp = maxi(0, s.hp - (amount - absorbed))
	_send_state(victim)
	if attacker == my_id():
		_on_hit(amount, head)
	elif attacker > 0 and Net.is_online() and attacker in multiplayer.get_peers():
		# 27-12: البوتات ids بتاعتها 1001+ ومش peers — rpc_id عليها بيرمي error كل طلقة.
		_on_hit.rpc_id(attacker, amount, head)
	if s.hp == 0:
		_on_killed(victim, attacker, weapon, head)
		if Net.is_online():
			_on_killed.rpc(victim, attacker, weapon, head)

func _broadcast_shot(id: int, weapon: String, from: Vector3, ends: PackedVector3Array) -> void:
	_on_shot(id, weapon, from, ends)
	if Net.is_online():
		_on_shot.rpc(id, weapon, from, ends)

func _send_state(id: int) -> void:
	var s := _stats(id)
	var args := [s.hp, s.armor, s.ammo, s.reserve, s.weapon, s.reload_end > 0.0]
	if id == my_id():
		_on_state.callv(args)
	elif id > 0 and Net.is_online() and id in multiplayer.get_peers():
		_on_state.rpc_id(id, args[0], args[1], args[2], args[3], args[4], args[5])

func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		if stats.has(my_id()) and stats[my_id()].hp <= 0:
			Net.local_input = Vector2.ZERO
		return
	local_tick += 1
	var all := _targets()
	for id: int in all:
		if not is_instance_valid(all[id]):
			continue
		if Net.is_online():
			if not history.has(id):
				history[id] = []
			history[id].append([Net.tick, all[id].global_position])
			if history[id].size() > Engine.physics_ticks_per_second:
				history[id].pop_front()
		var s := _stats(id)
		if s.hp <= 0 and Net.queues.has(id):
			Net.queues[id].clear()  # الميت مايتحركش
		if s.reload_end > 0.0 and _now() >= s.reload_end:
			var take := mini(int(wspec(str(s.weapon)).get("mag", 30)) - s.ammo, s.reserve)
			s.ammo += take
			s.reserve -= take
			s.reload_end = 0.0
			_send_state(id)

# ---------- عند اللاعب ----------
func _anim(id: int) -> Node:
	var all := _targets()
	if all.has(id) and is_instance_valid(all[id]):
		return all[id].get_node_or_null("Anim")
	return null

@rpc("authority", "call_remote", "unreliable", 4)
func _on_shot(id: int, weapon: String, from: Vector3, ends: PackedVector3Array) -> void:
	var a := _anim(id)
	if a:
		a.shoot()
	shot.emit(id, weapon, from, ends)

@rpc("authority", "call_remote", "reliable", 3)
func _on_state(hp: int, armor: int, ammo: int, reserve: int, weapon: String, reloading: bool) -> void:
	if not multiplayer.is_server():
		var s := _stats(my_id())
		s.hp = hp
		s.weapon = weapon
	if reloading:
		var a := _anim(my_id())
		if a:
			a.reload()
	my_state.emit(hp, armor, ammo, reserve, weapon, reloading)

@rpc("authority", "call_remote", "reliable", 3)
func _on_hit(damage: int, head: bool) -> void:
	hit_confirmed.emit(damage, head)

@rpc("authority", "call_remote", "reliable", 3)
func _on_killed(victim: int, killer: int, weapon: String, head: bool) -> void:
	var a := _anim(victim)
	if a:
		a.die()
	killed.emit(victim, killer, weapon, head)
