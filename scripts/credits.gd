extends CanvasLayer
# ٢٩-١٢: شاشة الحقوق — نسبة OpenStreetMap (ODbL) والخطوط (OFL). مطلوبة قانونًا.

const LINES := [
	"© OpenStreetMap contributors",
	"بيانات الخريطة تحت Open Database License (ODbL) v1.0",
	"https://www.openstreetmap.org/copyright",
	"",
	"الخطوط: IBM Plex Sans Arabic · Noto Sans Arabic — SIL Open Font License 1.1",
	"https://openfontlicense.org",
	"",
	"نص التراخيص الكامل جوه المشروع: data/licenses/",
]


func _ready() -> void:
	layer = 90
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var lbl := Label.new()
	lbl.text = "\n".join(LINES)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90))
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 60
	lbl.offset_top = 60
	lbl.offset_right = -60
	lbl.offset_bottom = -60
	add_child(lbl)
	print("CREDITS shown=1 lines=", LINES.size(), " osm=ODbL fonts=OFL license_file=", FileAccess.file_exists("res://data/licenses/LICENSE-ODbL.txt"))
