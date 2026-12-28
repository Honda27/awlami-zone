extends RefCounted
# ترميز snapshot: البايتات اللي بتتبعت على السلك.
# ٧ بايت للاعب: slot(u8) + x,y,z كل واحد i16.
# المقياس ١٠ = دقة ١٠ سم على مدى ±٣٢٧٦ م. (المقياس ١٠٠ كان بيدّي ±٣٢٧ م بس، وخريطة
# زون أكبر من كده — القياس أثبت إن اللاعب البعيد بيتقصّ عند ٣٢٧.)
# (النسخة القديمة كانت ١٦ بايت للاعب: i32 + ٣×float32.)

const SCALE := 10.0
const LIMIT := 3276.0

static func encode(entries: Array) -> PackedByteArray:
	var n: int = entries.size()
	var out := PackedByteArray()
	out.resize(1 + n * 7)
	out.encode_u8(0, n)
	var o := 1
	for e in entries:
		var s: int = e[0]
		var p: Vector3 = e[1]
		out.encode_u8(o, s)
		out.encode_s16(o + 1, int(round(clampf(p.x, -LIMIT, LIMIT) * SCALE)))
		out.encode_s16(o + 3, int(round(clampf(p.y, -LIMIT, LIMIT) * SCALE)))
		out.encode_s16(o + 5, int(round(clampf(p.z, -LIMIT, LIMIT) * SCALE)))
		o += 7
	return out

static func decode(bytes: PackedByteArray) -> Array:
	var out: Array = []
	if bytes.size() < 1:
		return out
	var n: int = bytes.decode_u8(0)
	var o := 1
	for i in n:
		if o + 7 > bytes.size():
			break
		out.append([
			int(bytes.decode_u8(o)),
			Vector3(
				float(bytes.decode_s16(o + 1)) / SCALE,
				float(bytes.decode_s16(o + 3)) / SCALE,
				float(bytes.decode_s16(o + 5)) / SCALE,
			),
		])
		o += 7
	return out


# تصحيح اللاعب المحلي: موقعه السلطوي + آخر رقم مدخل اتنفذ. ٨ بايت.
static func encode_ack(pos: Vector3, seq: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(8)
	out.encode_s16(0, int(round(clampf(pos.x, -LIMIT, LIMIT) * SCALE)))
	out.encode_s16(2, int(round(clampf(pos.y, -LIMIT, LIMIT) * SCALE)))
	out.encode_s16(4, int(round(clampf(pos.z, -LIMIT, LIMIT) * SCALE)))
	out.encode_u16(6, seq & 0xFFFF)
	return out

static func decode_ack(b: PackedByteArray) -> Array:
	if b.size() < 8:
		return [Vector3.ZERO, 0]
	return [
		Vector3(float(b.decode_s16(0)) / SCALE, float(b.decode_s16(2)) / SCALE, float(b.decode_s16(4)) / SCALE),
		int(b.decode_u16(6)),
	]
