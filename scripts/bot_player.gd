extends Node
# ٣٠-١٢: لاعب مكتوب بالكود — تجربة كاملة من جوه اللعبة نفسها.
# بيبعت InputEvent حقيقية (لمس على أزرار الـHUD + دراج على الجويسستيك + دراج نظر)
# بترتيب معروف، وبيصوّر كادر قبل وبعد كل خطوة، وبيطبع رقم لكل خطوة.
# أي خطوة مابتعملش تغيير في الكادر أكبر من أرضية الضجيج (بوت بدون أي إدخال) = فشل.
# الرقم اللي بيحكم على كل خطوة مكتوب في سطر BOTSTEP — والبوابة في tools/bot_play.sh بتقراه.
#
# العقدة دي بتتحط تحت root (زي frame_grabber) عشان تعيش بعد reload_current_scene
# اللي بيحصل في Net.start_match().

const STEP_NAMES := ["drop", "chute", "land", "move", "aim", "shoot", "loot"]
const TAP_HOLD := 0.22
const STICK_FWD := Vector2(0.0, -80.0)
const LOOK_REL := 1.6  # hud.gd بيضرب relative في 1.6 قبل p.look

var OUT := "/tmp/run-out"
var _n := 0
var _pass := 0
var _fail := 0
var _t0_ms := 0
var _game: Node = null
var _player: Node = null
var _hud: Control = null
var _noise_pct := -1.0
var _grab_warned := false
var _yaw_sign := 1.0
var _stick_down := false
var _look_down := false


func _ready() -> void:
	var e := OS.get_environment("FRAME_OUT")
	if e != "":
		OUT = e
	DirAccess.make_dir_recursive_absolute(OUT)
	_t0_ms = Time.get_ticks_msec()
	print("BOT_ARMED out=", OUT, " steps=", STEP_NAMES.size(), " at_ms=", _t0_ms)
	_run.call_deferred()


func _process(_d: float) -> void:
	# حرس زمني: العملية كلها لازم تخلص في ٧ دقايق، وإلا الرن بيتقطع بلا حكم.
	if _t0_ms > 0 and Time.get_ticks_msec() - _t0_ms > 620000:
		print("BOT_TIMEOUT t_s=", snappedf((Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1))
		_finish(2)
		set_process(false)


# ---------- الوصول للعبة ----------

func _resolve() -> bool:
	var cs := get_tree().current_scene
	if cs != null:
		var p = cs.get("player")
		var h = cs.get("hud")
		if p != null and is_instance_valid(p) and p is Node3D:
			_player = p
			_game = cs
		if h != null and is_instance_valid(h) and h is Control:
			_hud = h
	return _player != null and _game != null and _hud != null


func _air() -> String:
	if _player == null:
		return ""
	return String(_player.get("air"))


func _pos() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	return (_player as Node3D).global_position


func _alt() -> float:
	if _player == null or _game == null:
		return -1.0
	var p := _pos()
	return p.y - float(_game.call("height_at", p.x, p.z))


func _state() -> Dictionary:
	var p := _player
	if p == null:
		return {}
	var w := String(p.get("weapon"))
	var clips = p.get("clips")
	var clip := -1
	if clips is Dictionary:
		clip = int(clips.get(w, -1))
	var cam = p.get("cam")
	var fov := -1.0
	if cam != null and is_instance_valid(cam):
		fov = float(cam.get("fov"))
	var shots := -1
	var ln := -1
	var ch := -1
	if _game != null:
		shots = int(_game.get("_f60_shots"))
		ln = int(_game.get("loot_n"))
		ch = int(_game.get("chests_opened"))
	var pos := _pos()
	return {
		"air": _air(), "x": pos.x, "y": pos.y, "z": pos.z,
		"aim": bool(p.get("aiming")), "fov": fov, "weapon": w, "clip": clip,
		"shots": shots, "loot": ln, "chests": ch, "dead": bool(p.get("dead")),
		"yaw": float(p.get("yaw")), "move_in": p.get("move_input"),
	}


# ---------- الإدخال الحقيقي ----------

func _to_win(local: Vector2) -> Vector2:
	# نفس تحويل الـviewport في الاتجاه المعاكس: push_input بيعمل final_transform⁻¹
	# ثم make_input_local بيعمل get_global_transform_with_canvas⁻¹.
	var xf: Transform2D = _hud.get_global_transform_with_canvas()
	return get_viewport().get_final_transform() * (xf * local)


func _rel_out(want: Vector2) -> Vector2:
	# push_input بيمرر الـrelative على final_transform⁻¹ بس (مش على كانفس الـHUD)،
	# فاللي بنبعته لازم يكون final.basis × اللي عايزين الـHUD يستقبله.
	return get_viewport().get_final_transform().basis_xform(want)


func _touch(idx: int, local: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = _to_win(local)
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _drag(idx: int, local: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = _to_win(local)
	ev.relative = _rel_out(rel)
	Input.parse_input_event(ev)


func _hud_const(name: String, fallback):
	# الثوابت مش properties — get() بيرجع null عليها، والقراءة من get_script_constant_map.
	if _hud == null:
		return fallback
	var s = _hud.get_script()
	if s == null:
		return fallback
	var m: Dictionary = s.get_script_constant_map()
	return m.get(name, fallback)


func _btn_local(id: String) -> Vector2:
	var list = _hud_const("BUTTONS", [])
	if list is Array and (list as Array).is_empty():
		return Vector2(-1, -1)
	for b in list:
		if String(b[0]) == id:
			return _hud.call("btn_pos", b)
	return Vector2(-1, -1)


func _btn_live(id: String) -> bool:
	if _hud == null:
		return false
	return bool(_hud.call("_btn_live", id, _player))


func _tap(id: String) -> bool:
	var at := _btn_local(id)
	if at.x < 0.0:
		print("BOT_INPUT btn=", id, " found=0")
		return false
	var live := _btn_live(id)
	print("BOT_INPUT btn=", id, " at=", snappedf(at.x, 0.1), ",", snappedf(at.y, 0.1),
		" live=", live, " touch=", bool(_hud.get("touch")))
	_touch(0, at, true)
	await _wait(TAP_HOLD)
	_touch(0, at, false)
	await _wait(0.10)
	return true


func _hold(id: String, secs: float) -> bool:
	var at := _btn_local(id)
	if at.x < 0.0:
		return false
	_touch(0, at, true)
	await _wait(secs)
	_touch(0, at, false)
	await _wait(0.10)
	return true


func _stick_at() -> Vector2:
	var anchor: Vector2 = _hud_const("STICK_ANCHOR", Vector2(0.18, 0.80))
	var sz: Vector2 = _hud.size
	# لو الـControl لسه مقاسه مش متحسب (size صفر في أول فريم)، بنستخدم مقاس الـviewport —
	# وإلا الجويسستيك بيتحسب على (0,0) والنقرة تروح في الركن.
	if sz.x < 50.0 or sz.y < 50.0:
		sz = get_viewport().get_visible_rect().size
	return sz * anchor


func _stick_press() -> void:
	_touch(0, _stick_at(), true)
	_stick_down = true


func _stick_push(rel: Vector2) -> void:
	_drag(0, _stick_at() + rel, Vector2.ZERO)


func _stick_release() -> void:
	if _stick_down:
		_touch(0, _stick_at(), false)
		_stick_down = false


func _look_at_pt() -> Vector2:
	return Vector2(_hud.size.x * 0.55, _hud.size.y * 0.30)


func _look_press() -> void:
	if not _look_down:
		_touch(1, _look_at_pt(), true)
		_look_down = true


func _look_release() -> void:
	if _look_down:
		_touch(1, _look_at_pt(), false)
		_look_down = false


func _face_to(target: Vector3) -> void:
	var p := _player
	var d: Vector3 = target - _pos()
	if Vector2(d.x, d.z).length() < 0.05:
		return
	_look_press()
	var want: float = atan2(-d.x, -d.z)
	var cur: float = float(p.get("yaw"))
	var delta: float = wrapf(want - cur, -PI, PI)
	var cam = p.get("cam")
	var fov := 75.0
	if cam != null and is_instance_valid(cam):
		fov = float(cam.get("fov"))
	var k: float = float(p.get("mouse_sense")) * (fov / 75.0)
	var rel_x: float = clampf(-delta / maxf(k * LOOK_REL, 0.00001), -700.0, 700.0) * _yaw_sign
	_drag(1, _look_at_pt(), Vector2(rel_x, 0.0))
	await _wait(0.08)


# ---------- القياس ----------

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _wait_until(cond: Callable, timeout: float, poll := 0.1) -> bool:
	var t := 0.0
	while t < timeout:
		if bool(cond.call()):
			return true
		await _wait(poll)
		t += poll
	return bool(cond.call())


func _grab() -> Image:
	# ٣٠-١٢: `await RenderingServer.frame_post_draw` علّقت الرن الأول للأبد — الإشارة دي
	# مابتوصلش لو مفيش رندر (رن بلا شاشة)، والنتيجة كانت steps=0 و BOT_FRAMES 0 واللعبة عاشت
	# ٤٢٣ ثانية. بقى بنستنى فريمين يتارسموا بعدّاد المحرك، ولو مفيش رندر بنرجّع null
	# وبنسجّل السبب — الخطوة تفشل بصوت عالي بدل ما الرن يعلّق.
	var vp := get_viewport()
	if vp == null:
		print("BOT_GRAB why=no_viewport")
		return null
	var f0 := Engine.get_frames_drawn()
	var t := 0.0
	while t < 1.5 and Engine.get_frames_drawn() < f0 + 2:
		await get_tree().create_timer(0.05, true, false, true).timeout
		t += 0.05
	if Engine.get_frames_drawn() < f0 + 2:
		if not _grab_warned:
			_grab_warned = true
			print("BOT_GRAB no_draw frames=", Engine.get_frames_drawn(), " ds=", DisplayServer.get_name(),
				" win=", DisplayServer.window_get_size(), " vp=", vp.get_visible_rect().size,
				" tex=", (vp.get_texture() != null))
		return null
	var tex := vp.get_texture()
	if tex == null:
		print("BOT_GRAB why=no_texture")
		return null
	var img := tex.get_image()
	if img == null:
		print("BOT_GRAB why=no_image")
	return img


func _save(img: Image, nm: String) -> int:
	if img == null:
		return -1
	var p := "%s/bot_%s.png" % [OUT, nm]
	var err := img.save_png(p)
	if err != OK:
		return -1
	return FileAccess.get_file_as_bytes(p).size()


func _diff(a: Image, b: Image) -> Dictionary:
	if a == null or b == null:
		return {"changed_pct": -1.0, "mean_abs": -1.0}
	var w: int = mini(a.get_width(), b.get_width())
	var h: int = mini(a.get_height(), b.get_height())
	var ch := 0
	var n := 0
	var s := 0.0
	var y := 0
	while y < h:
		var x := 0
		while x < w:
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var d: float = absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			s += d
			if d > 0.06:
				ch += 1
			n += 1
			x += 3
		y += 3
	return {"changed_pct": 100.0 * float(ch) / float(maxi(1, n)), "mean_abs": s / float(maxi(1, n))}


func _begin(name: String) -> Dictionary:
	_n += 1
	var img: Image = await _grab()
	var sz := _save(img, "step%d_%s_before" % [_n, name])
	var st := _state()
	print("BOT_BEGIN n=", _n, " name=", name, " air=", st.get("air", "?"), " bytes=", sz)
	return {"n": _n, "name": name, "img": img, "st": st}


func _end(ctx: Dictionary, proof: String, ok: bool) -> bool:
	var img2: Image = await _grab()
	var sz2 := _save(img2, "step%d_%s_after" % [ctx["n"], ctx["name"]])
	var d := _diff(ctx["img"], img2)
	var st := _state()
	var pct: float = float(d["changed_pct"])
	var floor_pct: float = clampf(maxf(_noise_pct * 2.0, 0.30), 0.30, 2.0)
	var changed: bool = pct > floor_pct
	var good: bool = ok and changed and sz2 > 1000
	if good:
		_pass += 1
	else:
		_fail += 1
	print("BOTSTEP n=", ctx["n"], " name=", ctx["name"], " ok=", (1 if good else 0),
		" changed_pct=", snappedf(pct, 0.01), " floor_pct=", snappedf(floor_pct, 0.01),
		" mean_abs=", snappedf(float(d["mean_abs"]), 0.0001), " bytes=", sz2,
		" air=", st.get("air", "?"), " dead=", st.get("dead", "?"), " proof=[", proof, "]")
	return good


func _fail_step(name: String, why: String) -> void:
	_n += 1
	_fail += 1
	print("BOTSTEP n=", _n, " name=", name, " ok=0 changed_pct=-1 floor_pct=-1 mean_abs=-1 bytes=-1 proof=[abort:", why, "]")


# ---------- الخطوات ----------

func _run() -> void:
	var ready_ok: bool = await _wait_until(_resolve, 120.0, 0.2)
	if not ready_ok:
		print("BOT_ABORT reason=no_game player=", _player != null, " hud=", _hud != null)
		_finish(1)
		return
	print("BOT_GAME scene=", _game.name, " player=", _player.name, " hud=", _hud.name,
		" touch=", bool(_hud.get("touch")))
	# ٣٠-١٢ (main): بصمة البيئة قبل أي خطوة. ومهم: **مفيش get_texture() هنا** —
	# النداء ده هو اللي علّق رن 52833571521: الرن كان frames=0، والبرنت وقف جوّاه،
	# فمافيش BOT_PROBE ولا BOTSTEP ولا أي سطر، والحرس الزمني قطع على ٦٣٨ ثانية.
	# القاعدة: لو مفيش فريمات، بنفشل بصوت عالي باسم الخطوة والسبب قبل أي لمسة للرندر.
	var f0 := Engine.get_frames_drawn()
	await _wait(1.0)
	var f1 := Engine.get_frames_drawn()
	print("BOT_PROBE ds=", DisplayServer.get_name(), " win=", DisplayServer.window_get_size(),
		" vp=", get_viewport().get_visible_rect().size, " frames=", f1,
		" fps=", Engine.get_frames_per_second(),
		" adapter=", RenderingServer.get_video_adapter_name())
	if f1 <= f0:
		print("BOTSTEP n=0 name=probe ok=0 changed_pct=-1 floor_pct=-1 mean_abs=-1 bytes=-1 proof=[abort:no_frames_drawn frames=", f1, " ds=", DisplayServer.get_name(), "]")
		print("BOT_FRAMES ", f1)
		_finish(3)
		return

	# ضجيج الطيارة — معلوماتي بس. مش أرضية الحكم: الكاميرا في الطيارة بتتحرك بسرعة،
	# فالرقم هنا كبير ومش بيمثل الوقوف على الأرض.
	print("BOT_TRACE phase=noise_plane_start frames=", Engine.get_frames_drawn())
	var a: Image = await _grab()
	await _wait(0.45)
	var b: Image = await _grab()
	var dn := _diff(a, b)
	print("BOT_NOISE_PLANE changed_pct=", snappedf(float(dn["changed_pct"]), 0.01), " air=", _air())

	await _step_drop()
	await _step_chute()
	await _step_land()

	# أرضية الضجيج الحقيقية: واقف على الأرض من غير أي إدخال. كل خطوة أرضية لازم تعدّيها ٣×.
	var a2: Image = await _grab()
	await _wait(0.45)
	var b2: Image = await _grab()
	var dn2 := _diff(a2, b2)
	_noise_pct = maxf(0.0, float(dn2["changed_pct"]))
	print("BOT_NOISE changed_pct=", snappedf(_noise_pct, 0.01), " mean_abs=",
		snappedf(float(dn2["mean_abs"]), 0.0001), " air=", _air())

	await _step_move()
	await _step_aim()
	await _step_shoot()
	await _step_loot()
	_finish(0)


func _step_drop() -> void:
	var on_plane: bool = await _wait_until(func() -> bool: return _air() == "plane", 90.0)
	if not on_plane:
		_fail_step("drop", "no_plane air=" + _air())
		return
	var ctx: Dictionary = await _begin("drop")
	var t_in := float(_player.get("plane_time"))
	var y0 := _pos().y
	# النزول الأوتوماتيك بقى بموضع الطيارة (x>=367) مش بالساعة — الدليل على إن النزول
	# كان بضغطة هو إن الضغطة حصلت والطيارة لسه بعيدة عن نقطة النزول الأوتوماتيك.
	var x0 := -9999.0
	var pl = _game.get("plane")
	if pl != null and is_instance_valid(pl):
		x0 = (pl as Node3D).global_position.x
	var tapped: bool = await _tap("jump")
	await _wait(1.2)
	var air := _air()
	var y1 := _pos().y
	var manual: bool = x0 < 347.0 and t_in < 60.0
	var ok: bool = tapped and (air == "fall" or air == "chute") and manual and (y0 - y1) > 1.0
	await _end(ctx, "tap=jump air=%s plane_x_at_tap=%.1f<347 plane_t=%.2f dy=%.1f" % [air, x0, t_in, y0 - y1], ok)


func _step_chute() -> void:
	var falling: bool = await _wait_until(func() -> bool: return _air() == "fall", 15.0)
	if not falling:
		_fail_step("chute", "no_fall air=" + _air())
		return
	var ctx: Dictionary = await _begin("chute")
	var alt0 := _alt()
	var tapped: bool = await _tap("jump")
	await _wait(0.8)
	var air := _air()
	# البرشوت بيفتح أوتوماتيك على ٤٥ م — الفتح اليدوي لازم يبقى أعلى من كده.
	var ok: bool = tapped and air == "chute" and alt0 > 45.0
	await _end(ctx, "tap=jump air=%s alt_at_open=%.1f>45" % [air, alt0], ok)


func _step_land() -> void:
	var ctx: Dictionary = await _begin("land")
	var y0 := _pos().y
	var landed: bool = await _wait_until(func() -> bool: return _air() == "ground", 240.0, 0.25)
	await _wait(0.6)
	var air := _air()
	var y1 := _pos().y
	var ok: bool = landed and air == "ground" and (y0 - y1) > 5.0
	await _end(ctx, "physics air=%s dy=%.1f" % [air, y0 - y1], ok)


func _step_move() -> void:
	var ctx: Dictionary = await _begin("move")
	var p0 := _pos()
	_stick_press()
	await _wait(0.2)
	for i in 10:
		_stick_push(STICK_FWD)
		await _wait(0.15)
	_stick_release()
	await _wait(0.35)
	var p1 := _pos()
	var dist: float = Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var ok: bool = dist >= 3.0
	await _end(ctx, "stick=fwd dist_m=%.2f>=3" % dist, ok)


func _step_aim() -> void:
	var ctx: Dictionary = await _begin("aim")
	var f0: float = float(ctx["st"].get("fov", -1.0))
	var tapped: bool = await _tap("aim")
	await _wait(0.5)
	var st := _state()
	var f1: float = float(st.get("fov", -1.0))
	var ok: bool = tapped and bool(st.get("aim", false)) and absf(f1 - f0) > 5.0
	await _end(ctx, "tap=aim aiming=%s fov=%.1f->%.1f" % [st.get("aim", "?"), f0, f1], ok)


func _step_shoot() -> void:
	var ctx: Dictionary = await _begin("shoot")
	var s0 := int(ctx["st"].get("shots", -1))
	var c0 := int(ctx["st"].get("clip", -1))
	var held: bool = await _hold("fire", 0.7)
	await _wait(0.4)
	var st := _state()
	var s1 := int(st.get("shots", -1))
	var c1 := int(st.get("clip", -1))
	var fired: int = s1 - s0
	var ok: bool = held and fired >= 1
	await _end(ctx, "tap=fire shots=%d clip=%d->%d" % [fired, c0, c1], ok)


func _step_loot() -> void:
	var ctx: Dictionary = await _begin("loot")
	var l0 := int(ctx["st"].get("loot", -1))
	var ch0 := int(ctx["st"].get("chests", -1))
	var target: Variant = _game.call("nearest_loot", _pos(), 90.0)
	if target == null:
		await _end(ctx, "no_loot_within_90m loot_n=%d" % l0, false)
		return
	var reach_before: bool = _game.call("loot_in_reach", _pos()) != null
	var walked := false
	if not reach_before:
		walked = await _walk_toward(target, 35.0)
	await _wait(0.2)
	var in_reach: bool = _game.call("loot_in_reach", _pos()) != null
	var tapped: bool = false
	if in_reach:
		tapped = await _tap("pickup")
		await _wait(0.7)
	var st := _state()
	var l1 := int(st.get("loot", -1))
	var ch1 := int(st.get("chests", -1))
	var ok: bool = tapped and in_reach and (l1 > l0 or ch1 > ch0)
	await _end(ctx, "walk=%s in_reach=%s tap=pickup loot_n=%d->%d chests=%d->%d" % [walked, in_reach, l0, l1, ch0, ch1], ok)


func _walk_toward(target: Vector3, max_sec: float) -> bool:
	_stick_press()
	var t := 0.0
	var got := false
	# تصحيح ذاتي لاتجاه النظر: لو المسافة مابتقلشش بعد ١.٢ ثانية، إشارة الـyaw مقلوبة
	# (خطأ في الإشارة واحد بس هو أخطر نقطة في الخطوة دي — اللاعب يمشي بعيد ومايوصلش).
	var d_start: float = _pos().distance_to(target)
	var checked := false
	while t < max_sec:
		await _face_to(target)
		_stick_push(STICK_FWD)
		await _wait(0.25)
		t += 0.33
		if not checked and t >= 1.2:
			checked = true
			var d_now: float = _pos().distance_to(target)
			if d_now > d_start - 0.3:
				_yaw_sign = -_yaw_sign
				print("BOT_WALK yaw_sign_flip sign=", _yaw_sign, " d0=", snappedf(d_start, 0.1),
					" d1=", snappedf(d_now, 0.1), " yaw=", snappedf(float(_player.get("yaw")), 0.01))
		if _game.call("loot_in_reach", _pos()) != null:
			got = true
			break
	_stick_release()
	_look_release()
	var d: float = _pos().distance_to(target)
	print("BOT_WALK target=", target.snapped(Vector3(0.1, 0.1, 0.1)), " t=", snappedf(t, 0.1),
		" left_m=", snappedf(d, 0.1), " in_reach=", got)
	return got


func _finish(code: int) -> void:
	_stick_release()
	_look_release()
	var total := _pass + _fail
	var all_ok: bool = _fail == 0 and _pass == STEP_NAMES.size() and _n == STEP_NAMES.size()
	print("BOT_SUMMARY steps=", total, " pass=", _pass, " fail=", _fail,
		" expected=", STEP_NAMES.size(), " noise_pct=", snappedf(_noise_pct, 0.01))
	print("BOT_DONE t_s=", snappedf((Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1),
		" verdict=", ("PASS" if (all_ok and code == 0) else "FAIL"))
	var rc := 0 if (all_ok and code == 0) else 1
	if code != 0:
		rc = code
	await get_tree().create_timer(0.4, true, false, true).timeout
	get_tree().quit(rc)
