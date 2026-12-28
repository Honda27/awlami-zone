extends "res://scripts/character.gd"

var target
var think_left = 0.0
var reaction = 0.0
var goal = Vector3.ZERO
var strafe = 1.0
var stuck = 0.0
var last_spot = Vector3.ZERO
var skill = 1.0


func setup_bot(owner_game, uniform: Color, blocky_idx: int = -1):
	setup(owner_game, uniform, blocky_idx)
	skill = randf_range(0.7, 1.4)
	# 28-12 (main): صحة البوت ١٣٠ اتجربت ورجعت ١٠٠ — الرن بقى أبطأ من الهدف
	# عند t=60 (٢٩ حي بدل ٢٤–٢٧). الانسحاب لوحده كفاية.
	hp = 100.0
	max_hp = 100.0
	# 28-12 (main ٨:٢٦): كان ٣٥–٤٧ ثانية — يعني أول ٦٠ ثانية (اللي بنحكم بيها) مفيهاش
	# ولا اشتباك. بقى ٢٠–٢٤.
	_engage_at = 20.0 + randf_range(0.0, 4.0)
	air = "chute"
	# ٢٤-١٢: البوتات كانت بتتحط على ارتفاع الطيارة (١٦٥م) وتهبط ببراشوت ٩ م/ث = ~١٨ ثانية،
	# فالماتش كان بيستنى دقيقة قبل ما حد يلعب. بقت على ٤٥م فوق الأرض = ~٥ ثواني.
	var _g0: float = game.height_at(global_position.x, global_position.z)
	global_position.y = _g0 + 45.0
	print("BOT_SPAWN y=", snappedf(global_position.y, 0.1), " ground=", snappedf(_g0, 0.1), " x=", snappedf(global_position.x, 0.1))
	chute_mesh.visible = true
	weapon = ["pistol", "pistol", "smg", "ar"].pick_random()
	give_weapon(weapon)
	rig.set_long_gun(WEAPONS[weapon]["len"])
	goal = game.random_ground_point(Vector2.ZERO, game.HALF * 0.8)
	# 27-12: أول قرار بعد ٠٫٢٥–٠٫٤٥ ثانية حقيقية (كان بزمن المحاكاة).
	think_left = randf_range(0.25, 0.45)
	_think_until_ms = GameClock.until(think_left)
	_stuck_mark_ms = GameClock.now_ms()


static var perf_us := 0
static var perf_frames := 0


# 22-12 (طلب main ٦:١١): الـAI كان بيدور ٦٠ مرة/ث = ١٫١٦ مللي للبوت × ٢٩ = ٣٣٫٥ مللي للإطار.
# البوت مش محتاج قرار ٦٠ مرة/ث. الدور بقى round-robin: كل بوت بيحدّث جسمه مرة كل
# AI_DIV إطار (٦٠/٥ = ١٢ هرتز) وبياخد delta مضروبة في AI_DIV عشان الحركة تفضل بنفس السرعة.
# بين التحديثات البوت بيقف مكانه مش بيجمّد منطقياً — الحركة بتتكامل على نفس المدة.
static var ai_div := 1
var ai_slot := 0
# 27-12: جدولة البوت بقت بالزمن الحقيقي — كانت بعدد فريمات الفيزيك، فبتنزل مع سقف الخطوات.
var _ai_last_ms := 0
var _think_until_ms := 0
var _reaction_until_ms := 0
var _engage_at := 45.0
var _stuck_mark_ms := 0

func _physics_process(delta):
	var _t0 := Time.get_ticks_usec()
	# ٢٤-١٢: move_and_slide() بيتحرك بدلتا الفريم الحقيقي، مش بالدلتا المضروبة في ai_div.
	# فالبوت في الهوا كان بينزل بسرعة ٩/ai_div (مقيس: ٤٥م في ٢٣ ثانية بدل ٥).
	# في الهوا بنشغّله كل فريم بدلتا حقيقية؛ على الأرض التقسيم زي ما هو.
	if air != "ground":
		_body(delta)
	elif ai_div <= 1:
		_body(delta)
	else:
		# 27-12: الدور بزمن حقيقي (ai_div/٦٠ ثانية) بدل باقي قسمة على عدد فريمات الفيزيك.
		var _period_ms := int(round(1000.0 * float(ai_div) / 60.0))
		if _ai_last_ms == 0:
			_ai_last_ms = GameClock.now_ms() - int(float(ai_slot) / float(ai_div) * float(_period_ms))
		if GameClock.now_ms() - _ai_last_ms >= _period_ms:
			_ai_last_ms = GameClock.now_ms()
			_body(delta * float(ai_div))
	perf_us += Time.get_ticks_usec() - _t0
	perf_frames += 1


func _body(delta):
	update_ground_shadow()
	if puppet:
		puppet_tick(delta)
		return
	if dead:
		rig.animate(delta, 0.0, stance, 0.0, true)
		return
	if game.over:
		return
	if air != "ground":
		fall_with_chute(delta, Vector3.ZERO)
		# 24-12 (main ٢:١٨): البوت في الهوا ما كانش بينادي animate خالص — فكان واقف على T-pose
		# طول مرحلة الطيارة/المظلة. بقى بيلعب وقفة وهو نازل.
		rig.animate(delta, 0.0, stance, 0.0, false)
		return
	tick_weapon(delta)
	think_left = GameClock.remaining_s(_think_until_ms)
	if think_left <= 0.0:
		think_left = randf_range(0.25, 0.45)
		_think_until_ms = GameClock.until(think_left)
		_think()

	var move = Vector3.ZERO
	var has_target = is_instance_valid(target) and not target.dead
	if has_target:
		var to = target.eye_position() - eye_position()
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), min(1.0, delta * 9.0))
		pitch = atan2(to.y, Vector2(to.x, to.z).length())
		reaction = GameClock.remaining_s(_reaction_until_ms)
		if reaction <= 0.0:
			var miss = clamp(to.length() / 25.0, 0.8, 4.0) / skill
			# 28-12 (main): أول ٤٥ ثانية دقة البوت أوطى بكتير — اللاعب لازم يعيش.
			if _grace():
				miss *= 3.0
			# 28-12 (main): بعد ١٥ متر الانتشار بيكبر — البوت خطر تحت ١٠ متر بس.
			miss += minf(maxf(to.length() - 15.0, 0.0) * 1.5, 12.0)
			try_fire(target.eye_position() - Vector3(0, 0.45, 0), miss)
		var side = Basis(Vector3.UP, yaw) * Vector3(strafe, 0, 0)
		move = side * 0.6
		if to.length() > 45.0 and weapon != "sniper":
			move += Vector3(to.x, 0, to.z).normalized() * 0.7
	else:
		var to = goal - global_position
		to.y = 0
		if to.length() < 3.0:
			goal = _next_goal()
		move = to.normalized()
		yaw = lerp_angle(yaw, atan2(-move.x, -move.z), min(1.0, delta * 6.0))
		pitch = 0.0

	rotation.y = yaw
	var speed = SPEEDS[stance] * 0.8
	velocity.x = move.x * speed
	velocity.z = move.z * speed
	velocity.y -= GRAVITY * delta
	move_and_slide()
	keep_inside_map()

	if _stuck_mark_ms == 0:
		_stuck_mark_ms = GameClock.now_ms()
	stuck = GameClock.elapsed_s(_stuck_mark_ms)
	if stuck > 1.0:
		if global_position.distance_to(last_spot) < 0.8:
			strafe = -strafe
			goal = game.random_ground_point(Vector2(global_position.x, global_position.z), 25.0)
			if is_on_floor() and not has_target:
				velocity.y = 6.0
		last_spot = global_position
		stuck = 0.0
		_stuck_mark_ms = GameClock.now_ms()
	rig.animate(delta, Vector2(velocity.x, velocity.z).length(), stance, pitch, false)


func _think():
	if clips[weapon] <= 0:
		start_reload()
	if hp < 45.0:
		heal()
	# 28-12 (main): تحت ٣٠٪ البوت بينسحب وبيستخدم ضمادة — مش بيكمل قتال لحد الموت.
	if hp < max_hp * 0.30:
		_flee_and_heal()
		return
	if reserve[weapon] < 10:
		reserve[weapon] += 30
	# 28-12 (main): بره ٧٥٪ من الدايرة البوت بيجري ناحية النص — مش بيقاتل.
	# قبله كان بيفضل بره لحد ما الدايرة تقتله (١٠ من ٢٤ موتة كانت بالزون).
	var _flat := Vector2(global_position.x, global_position.z)
	if _flat.distance_to(game.zone_center) > game.zone_radius * 0.92:
		target = null
		goal = game.random_ground_point(game.zone_center, maxf(6.0, game.zone_radius * 0.35))
		game.pickup_near(self)
		return
	var best = null
	var best_d = 130.0 if weapon == "sniper" else 95.0
	for other in game.fighters:
		if other == self or other.dead or other.air != "ground":
			continue
		# 28-12 (main): أول ٤٥–٦٥ ثانية البوت بيلعب ويستكشف — مش بيدخل اشتباك خالص.
		if _quiet():
			continue
		# 28-12 (main): اللاعب محمي ٤٥ ثانية بالظبط — حتى لو البوت بدأ يستكشف بدري.
		if other == game.player and game != null and float(game.match_time) < 15.0:
			continue
		var d = global_position.distance_to(other.global_position)
		if other.stance == 2:
			d *= 1.6
		elif other.stance == 1:
			d *= 1.25
		# ٢٨-١٢ (main ١٠:٢٥): البوتات كانت بتتخانق مع بعض وتتجاهل اللاعب (hp_end=100 في ٨٠ ثانية).
		# اللاعب بقى هدف مفضّل لما يبقى في مدى ٤٥ م.
		if other == game.player and d < 45.0:
			d *= 0.55
		if d < best_d and _can_see(other):
			best = other
			best_d = d
	# لو كان في اشتباك ولسه في فترة الاستكشاف، بيسيبه ويمشي في اتجاه تاني.
	if target != null and _quiet():
		target = null
		goal = game.random_ground_point(Vector2(global_position.x, global_position.z), 45.0)
		strafe = -strafe
	if best != target:
		target = best
		reaction = (randf_range(0.8, 1.2) if _grace() else randf_range(0.5, 1.1) / skill)
		_reaction_until_ms = GameClock.until(reaction)
	if target:
		if randf() < 0.25:
			strafe = -strafe
		if randf() < 0.15:
			set_stance(1)
		elif randf() < 0.2:
			set_stance(0)
	else:
		set_stance(0)
		var flat = Vector2(global_position.x, global_position.z)
		if game.alive_count() <= 4:
			# 22-12: آخر اللاعبين بيتمنطقوا ناحية مركز الدائرة كل ما يفكروا — قبل كده كانوا بيقفوا مكانهم
			goal = game.random_ground_point(game.zone_center, maxf(5.0, game.zone_radius * 0.15))
		elif flat.distance_to(game.zone_center) > game.zone_radius * 0.85:
			goal = game.random_ground_point(game.zone_center, game.zone_radius * 0.5)
	game.pickup_near(self)


func _next_goal() -> Vector3:
	# 22-12: آخر اللاعبين لازم يتلاقوا — كانوا بيفضلوا يلفوا في دايرة واسعة والجولة مبتخلصش
	if game.alive_count() <= 4:
		return game.random_ground_point(game.zone_center, maxf(6.0, game.zone_radius * 0.22))
	# ٢٨-١٢ (main ١٠:٢٥): لو اللاعب قريب، البوت يقرب منه بدل ما يلف على اللوت.
	if game.player != null and not game.player.dead:
		var _dp: float = global_position.distance_to(game.player.global_position)
		if _dp < 80.0 and randf() < 0.65:
			return game.player.global_position + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
	var nearest = game.nearest_loot(global_position, 40.0)
	if nearest != null and randf() < 0.6:
		return nearest
	return game.random_ground_point(game.zone_center, min(game.zone_radius * 0.8, game.HALF * 0.9))


# 28-12 (main): أول ٦٠ ثانية من الماتش — البوتات أضعف (دقة + رد فعل + ضرر في character.gd).
func _grace() -> bool:
	return game != null and float(game.match_time) < 60.0


# 28-12 (main): فترة الاستكشاف — مفيش اشتباك قبل ٤٥ ثانية، وكل بوت بيدخل
# في وقت مختلف (٤٥–٦٥) عشان الموت ما يبقاش دفعة واحدة.
# 28-12 (main): انسحاب — يبعد عن أقرب عدو وضمادة.
func _flee_and_heal() -> void:
	target = null
	heal()
	var away := Vector3.ZERO
	var nd := 1e9
	for o in game.fighters:
		if o == self or o.dead:
			continue
		var d: float = o.global_position.distance_to(global_position)
		if d < nd:
			nd = d
			away = global_position - o.global_position
	if nd < 1e8:
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3.FORWARD
		goal = global_position + away.normalized() * 35.0
		goal.y = game.height_at(goal.x, goal.z)
	else:
		goal = game.random_ground_point(global_position, 30.0)
	if not get_meta("fled", false):
		set_meta("fled", true)
		print("BOT_FLEE who=", name, " hp=", snappedf(hp, 1.0), " t=", snappedf(float(game.match_time), 0.1))


func _quiet() -> bool:
	return game != null and float(game.match_time) < _engage_at


func _can_see(other) -> bool:
	var query = PhysicsRayQueryParameters3D.create(eye_position(), other.eye_position(), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func on_hurt(attacker):
	if attacker and not attacker.dead and attacker != target:
		target = attacker
		reaction = (randf_range(0.8, 1.2) if _grace() else randf_range(0.3, 0.7) / skill)
		_reaction_until_ms = GameClock.until(reaction)
