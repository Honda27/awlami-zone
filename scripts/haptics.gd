extends Node
## اهتزاز الجهاز. كل الأرقام (المدة والقوة) في data/haptics.json — مفيش رقم في الكود.

const DATA_PATH := "res://data/haptics.json"

var data: Dictionary = {}
var enabled := true
var driver: Callable = Callable()
var fired: Array = []

func _ready() -> void:
	if data.is_empty():
		load_data()
	if not driver.is_valid():
		driver = Callable(Input, "vibrate_handheld")

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("HAPTIC data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())
	enabled = bool(data.get("enabled_default", true))

func apply_settings(settings: Dictionary) -> void:
	if settings.has("haptics_enabled"):
		enabled = bool(settings["haptics_enabled"])
		print("HAPTIC settings enabled=%s" % str(enabled).to_lower())

func events() -> Array:
	if not data.has("events"):
		return []
	var k: Array = data["events"].keys()
	k.sort()
	return k

func fire(event_name: String) -> bool:
	if not data.has("events") or not data["events"].has(event_name):
		print("HAPTIC skip event=%s reason=unknown" % event_name)
		return false
	if not enabled:
		print("HAPTIC skip event=%s reason=disabled" % event_name)
		return false
	var e: Dictionary = data["events"][event_name]
	var ms := int(e["ms"])
	var amp := int(e["amplitude"])
	if driver.is_valid():
		driver.call(ms, amp)
	fired.append({"event": event_name, "ms": ms, "amp": amp})
	print("HAPTIC fire event=%s ms=%d amp=%d" % [event_name, ms, amp])
	return true
