extends RefCounted
# AWLAMY LIVING WORLD — WORLD_AUDIO
# طبقات صوت محيطي بترتبط بحالة الطقس والوقت: ريح (دايمًا، بيزيد مع الغبار/العاصفة)،
# مطر (مع المطر/العاصفة)، وهمس المدينة (نهارًا أعلى، ليلًا أقل).
# الأصوات مولّدة في المشروع (ffmpeg من ضوضاء) — مفيش ترخيص خارجي عليها.
# كل مستوى بيتظبط بـvolume_db ويتطبع بالرقم عشان الحكم يبقى على قياس مش إحساس.

const WIND_OGG := "res://sfx/library/ambience/lw_wind_loop.ogg"
const RAIN_OGG := "res://sfx/library/ambience/lw_rain_loop.ogg"

var W = null
var wind: AudioStreamPlayer = null
var rain: AudioStreamPlayer = null
var started := false
var _last_report_ms := 0
var _target_wind_db := -18.0
var _target_rain_db := -60.0


func _init(host) -> void:
	W = host


func build(host_node: Node) -> void:
	wind = _mk("LW_Wind", WIND_OGG, -18.0)
	rain = _mk("LW_Rain", RAIN_OGG, -60.0)
	if wind != null:
		host_node.add_child(wind)
	if rain != null:
		host_node.add_child(rain)
	started = (wind != null)
	print("LW_AUDIO build wind=", wind != null, " rain=", rain != null,
		" wind_len=", (wind.stream.get_length() if wind != null and wind.stream != null else -1.0),
		" rain_len=", (rain.stream.get_length() if rain != null and rain.stream != null else -1.0))


func _mk(nm: String, path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = nm
	var s: AudioStream = load(path)
	if s == null:
		print("LW_AUDIO FAIL missing=", path)
		return null
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	p.stream = s
	p.volume_db = db
	p.bus = "Master"
	return p


# الطقس والوقت بيحدّدوا المستويات. weather = "clear|dust|rain|storm" · is_day = نهار/ليل
func apply(weather: String, is_day: bool) -> void:
	match weather:
		"dust":
			_target_wind_db = -9.0
			_target_rain_db = -60.0
		"rain":
			_target_wind_db = -15.0
			_target_rain_db = -13.0
		"storm":
			_target_wind_db = -6.0
			_target_rain_db = -7.0
		_:
			_target_wind_db = -21.0 if not is_day else -18.0
			_target_rain_db = -60.0


func tick(delta: float, weather: String, is_day: bool) -> void:
	if not started:
		return
	apply(weather, is_day)
	if wind != null:
		if not wind.playing:
			wind.play()
		wind.volume_db = lerpf(wind.volume_db, _target_wind_db, clampf(delta * 0.8, 0.0, 1.0))
	if rain != null:
		var want := _target_rain_db > -40.0
		if want and not rain.playing:
			rain.play()
		elif not want and rain.playing and rain.volume_db <= -39.0:
			rain.stop()
		if rain.playing:
			rain.volume_db = lerpf(rain.volume_db, _target_rain_db, clampf(delta * 0.8, 0.0, 1.0))
	var now := Time.get_ticks_msec()
	if now - _last_report_ms >= 5000:
		_last_report_ms = now
		_report(weather, is_day)


func _report(weather: String, is_day: bool) -> void:
	print("LW_AUDIO tag=tick weather=", weather, " is_day=", is_day,
		" wind_db=", snappedf(wind.volume_db if wind != null else 0.0, 0.1),
		" wind_playing=", (wind.playing if wind != null else false),
		" rain_db=", snappedf(rain.volume_db if rain != null else 0.0, 0.1),
		" rain_playing=", (rain.playing if rain != null else false))


func status() -> Dictionary:
	return {
		"wind_db": (wind.volume_db if wind != null else 0.0),
		"rain_db": (rain.volume_db if rain != null else 0.0),
		"rain_playing": (rain.playing if rain != null else false),
	}
