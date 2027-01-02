extends RefCounted
# 27-12: ساعة اللعب — الزمن الحقيقي بدل delta بتاع المحرك.
# delta في _process و_physics_process بيتحسب من ساعة المحاكاة. لما سقف خطوات الفيزيك
# (Engine.max_physics_steps_per_frame) يوقف المحاكاة، الاتنين بيبطأوا معاها — حتى لو
# delta مستخدم صح في كل الحسابات (توثيق Godot: class_engine · max_physics_steps_per_frame).
# فكل مؤقت في اللعب بياخد وقته من هنا: Time.get_ticks_msec() = الساعة الحقيقية للجهاز.
#
# كل الدوال عديمة الحالة (stateless): النداء المتكرر في نفس الفريم بيرجع نفس النتيجة،
# فمفيش عد مزدوج لو الفيزيك نفّذت خطوتين في فريم واحد، ومفيش حالة بتتنسى تتشال.


static func now_ms() -> int:
	return Time.get_ticks_msec()


# موعد نهائي بعد (ثواني) من دلوقتي.
static func until(seconds: float) -> int:
	return now_ms() + int(round(maxf(seconds, 0.0) * 1000.0))


# الفاضل لموعد نهائي بالثواني — ما بينزلش تحت صفر.
static func remaining_s(deadline_ms: int) -> float:
	if deadline_ms <= 0:
		return 0.0
	return maxf(0.0, float(deadline_ms - now_ms()) / 1000.0)


# اللي فات من لحظة (ms) بالثواني — ما بينزلش تحت صفر.
static func elapsed_s(since_ms: int) -> float:
	if since_ms <= 0:
		return 0.0
	return maxf(0.0, float(now_ms() - since_ms) / 1000.0)
