class_name TerrainField
extends RefCounted

func _init() -> void:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("map") and _d["map"].has("terrain_patch_half"):
			HALF = float(_d["map"]["terrain_patch_half"])
# تضاريس أولامي زون — 500×500 م، شبكة 5×5 خلية كل واحدة 100 م، 3 طبقات ارتفاع: 0 / 8 / 20 م.
# كل خلية ليها طبقة من جدول ثابت، والانتقال بين الطبقات بممر (ramp) مش حيطة.
# المصدر الوحيد للحقيقة في الارتفاع — أي حاجة عايزة تعرف الأرض كام تستخدم height().

static var HALF: float = 250.0  # terrain_patch_half من data/zone_modes.json — منطقة تضاريس قريبة، مش مقاس اللعب
const CELL := 100.0          # خلية POI
const GRID := 5              # 5×5 = 25 خلية
const TIER_H := [0.0, 8.0, 20.0]
const WATER_Y := -1.2

# جدول الطبقات: 0 = سهل (0 م) · 1 = هضبة وسطى (8 م) · 2 = تلال (20 م)
const TIERS := [
	[0, 0, 1, 1, 2],
	[0, 0, 1, 2, 2],
	[1, 0, 1, 1, 2],
	[1, 1, 0, 1, 1],
	[0, 1, 0, 0, 1],
]

# 27-12 (main ٣:١٢): كل خريطة ليها أرضها. الجدول الواحد كان بيخلي التلاتة نفس التضاريس.
# v0 مدينة على سهل شبه مستوي بتلال على الأطراف · v1 قرية في وديان وتلال ·
# v2 صناعية على سهل ساحلي مستوي. الأرقام: معامل التمويج والحدّة لكل variant.
const TIERS_V0 := [
	[1, 0, 0, 0, 1],
	[0, 0, 0, 0, 1],
	[0, 0, 0, 0, 0],
	[1, 0, 0, 0, 0],
	[2, 1, 0, 0, 1],
]
const TIERS_V1 := [
	[2, 1, 0, 1, 2],
	[1, 0, 0, 1, 2],
	[0, 0, 1, 2, 2],
	[1, 1, 2, 2, 1],
	[2, 1, 1, 0, 0],
]
const TIERS_V2 := [
	[0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0],
	[0, 0, 0, 0, 1],
	[1, 1, 0, 0, 2],
]

static var variant := 0

static func set_variant(v: int) -> void:
	variant = clampi(v, 0, 2)


static func _tier_table() -> Array:
	if variant == 1:
		return TIERS_V1
	if variant == 2:
		return TIERS_V2
	return TIERS_V0

const RAMP := 0.33           # نسبة الخلية اللي فيها الميل، والباقي مستوي

static var _detail: FastNoiseLite
static var _ridge: FastNoiseLite
static var _warp: FastNoiseLite
static var _ready := false


static func _init_noise() -> void:
	if _ready:
		return
	_detail = FastNoiseLite.new()
	_detail.seed = 31
	_detail.frequency = 0.018
	_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_detail.fractal_octaves = 4
	_warp = FastNoiseLite.new()
	_warp.seed = 505
	_warp.frequency = 0.0045
	_warp.fractal_type = FastNoiseLite.FRACTAL_FBM
	_warp.fractal_octaves = 2
	_ridge = FastNoiseLite.new()
	_ridge.seed = 77
	_ridge.frequency = 0.010
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_ready = true


static func tier_cell(i: int, j: int) -> int:
	return _tier_table()[clampi(j, 0, GRID - 1)][clampi(i, 0, GRID - 1)]


static func cell_center(i: int, j: int) -> Vector2:
	return Vector2(-HALF + CELL * (i + 0.5), -HALF + CELL * (j + 0.5))


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int(floor((x + HALF) / CELL)), 0, GRID - 1), clampi(int(floor((z + HALF) / CELL)), 0, GRID - 1))


static func tier_height_at(x: float, z: float) -> float:
	var c := cell_of(x, z)
	return TIER_H[tier_cell(c.x, c.y)]


# 27-12 (main ٤:٤٧): تضاريس من بيانات ارتفاع حقيقية (Mapzen/AWS Terrarium z15, ٤٫٨ م/بكسل).
# الملف: data/dem_zone_512.bin — اللاذقية (سوريا) — ٥١٢×٥١٢ int16 (متر فوق سطح البحر)، بيغطي ٢٠٧٠×٢٠٧٠ م.
# العيّنة bilinear جوّه height() بس — الميش وعدد الرؤوس وأنظمة الشوارع/المدينة زي ما هي.
const DEM_N := 512
const DEM_SPAN := 2070.0
const DEM_SEA_OFFSET := -1.5   # بحر الـDEM (٠ م) ينزل تحت سطح مية اللعبة (−1.2)
static var _dem: PackedFloat32Array = PackedFloat32Array()
static var _dem_ok := false


static func _load_dem() -> void:
	if _dem_ok:
		return
	var f := FileAccess.open("res://data/dem_zone_512.bin", FileAccess.READ)
	if f == null:
		print("DEM missing res://data/dem_zone_512.bin — رجعنا للتضاريس المولّدة")
		return
	var buf := f.get_buffer(DEM_N * DEM_N * 2)
	if buf.size() < DEM_N * DEM_N * 2:
		print("DEM short buf=", buf.size())
		return
	_dem.resize(DEM_N * DEM_N)
	var mn := 99999.0
	var mx := -99999.0
	for i in DEM_N * DEM_N:
		var v := float(buf.decode_s16(i * 2)) + DEM_SEA_OFFSET
		_dem[i] = v
		mn = minf(mn, v)
		mx = maxf(mx, v)
	_dem_ok = true
	print("DEM loaded n=", DEM_N, " span_m=", int(DEM_SPAN), " min=", snappedf(mn, 0.1), " max=", snappedf(mx, 0.1))


static func dem_sample(x: float, z: float) -> float:
	_load_dem()
	if not _dem_ok:
		return NAN
	var u: float = (x + DEM_SPAN * 0.5) / DEM_SPAN * float(DEM_N - 1)
	var v: float = (z + DEM_SPAN * 0.5) / DEM_SPAN * float(DEM_N - 1)
	u = clampf(u, 0.0, float(DEM_N - 1) - 0.001)
	v = clampf(v, 0.0, float(DEM_N - 1) - 0.001)
	var i0 := int(floor(u))
	var j0 := int(floor(v))
	var fu := u - float(i0)
	var fv := v - float(j0)
	var h00: float = _dem[j0 * DEM_N + i0]
	var h10: float = _dem[j0 * DEM_N + i0 + 1]
	var h01: float = _dem[(j0 + 1) * DEM_N + i0]
	var h11: float = _dem[(j0 + 1) * DEM_N + i0 + 1]
	return lerpf(lerpf(h00, h10, fu), lerpf(h01, h11, fu), fv)


static func height(x: float, z: float) -> float:
	var dh := dem_sample(x, z)
	if not is_nan(dh):
		# حافة الخريطة: نزول للمية زي قبل — عشان منطق الساحل يفضل شغال
		var edge := maxf(absf(x), absf(z))
		var lim := DEM_SPAN * 0.5
		if edge > lim - 6.0:
			dh = lerpf(dh, -4.0, smoothstep(lim - 6.0, lim + 26.0, edge))
		return dh
	return _height_noise(x, z)


static func _height_noise(x: float, z: float) -> float:
	_init_noise()
	# كسر حدود الخلايا: إزاحة الضجيج بتحوّل حدود الـ100 م لخطوط عضوية
	var wx := x + _warp.get_noise_2d(x, z) * 30.0
	var wz := z + _warp.get_noise_2d(x + 1000.0, z - 1000.0) * 30.0
	var f := (wx + HALF - CELL * 0.5) / CELL
	var g := (wz + HALF - CELL * 0.5) / CELL
	var i0 := clampi(int(floor(f)), 0, GRID - 2)
	var j0 := clampi(int(floor(g)), 0, GRID - 2)
	var tu := clampf(f - i0, 0.0, 1.0)
	var tv := clampf(g - j0, 0.0, 1.0)
	var su := smoothstep(RAMP, 1.0 - RAMP, tu)
	var sv := smoothstep(RAMP, 1.0 - RAMP, tv)
	var h00: float = TIER_H[tier_cell(i0, j0)]
	var h10: float = TIER_H[tier_cell(i0 + 1, j0)]
	var h01: float = TIER_H[tier_cell(i0, j0 + 1)]
	var h11: float = TIER_H[tier_cell(i0 + 1, j0 + 1)]
	var h := lerpf(lerpf(h00, h10, su), lerpf(h01, h11, su), sv)
	# تمويج صغير — أقوى على المرتفعات، هادي على الأسطح المستوية
	var det := _detail.get_noise_2d(x, z)
	var amp := 1.0
	if variant == 1:
		amp = 2.4
	elif variant == 2:
		amp = 0.35
	h += det * amp * (0.55 + 1.60 * smoothstep(2.0, 14.0, h))
	# حواف صخرية على طبقة الـ20 م
	if h > 13.0:
		var r: float = _ridge.get_noise_2d(x, z) * 0.5 + 0.5
		var ramp := 1.0
		if variant == 1:
			ramp = 1.9
		elif variant == 2:
			ramp = 0.5
		h += r * r * 6.5 * ramp * smoothstep(13.0, 18.0, h)
	# الساحل: نزول للمية برة منطقة اللعب
	var edge := maxf(absf(x), absf(z))
	if edge > HALF - 6.0:
		h = lerpf(h, -4.0, smoothstep(HALF - 6.0, HALF + 26.0, edge))
	return h


static func macro(x: float, z: float) -> float:
	_init_noise()
	return clampf(_detail.get_noise_2d(x * 0.55, z * 0.55) * 0.5 + 0.5, 0.0, 1.0)


static func slope_at(x: float, z: float, d := 1.5) -> float:
	var hx := height(x + d, z) - height(x - d, z)
	var hz := height(x, z + d) - height(x, z - d)
	return Vector2(hx, hz).length() / (2.0 * d)


static func is_flat(x: float, z: float, max_slope := 0.10) -> bool:
	return slope_at(x, z) <= max_slope


# نقطة مستوية جوه خلية معيّنة (للـPOI) — بترجع مركز قريب من سطح الطبقة
static func flat_spot(i: int, j: int, rng: RandomNumberGenerator, radius := 26.0) -> Vector3:
	var c := cell_center(i, j)
	var best := Vector3(c.x, height(c.x, c.y), c.y)
	var best_s := 99.0
	for k in 24:
		var a := rng.randf() * TAU
		var r := rng.randf() * radius
		var x := c.x + cos(a) * r
		var z := c.y + sin(a) * r
		var s := slope_at(x, z)
		if s < best_s:
			best_s = s
			best = Vector3(x, height(x, z), z)
			if s < 0.05:
				break
	return best


static func tier_areas() -> Array:
	var counts := [0, 0, 0]
	for j in GRID:
		for i in GRID:
			counts[tier_cell(i, j)] += 1
	return [counts[0] * CELL * CELL, counts[1] * CELL * CELL, counts[2] * CELL * CELL]
