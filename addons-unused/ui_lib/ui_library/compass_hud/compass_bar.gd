@tool
class_name CompassBar
extends Control
## PUBG-style compass strip.
##
## Built from the Kenney UI Pack sprites that already ship in the project
## (assets/ui/kenney_ui) - the four cardinal arrows and the flat panel.
## Nothing here is drawn from scratch except the tick lines and the centre
## marker, which are 1-2 px lines that no library ships as a sprite.
##
## Install:
##   1. drop this folder in res://compass_hud/
##   2. add compass_hud.tscn to your HUD CanvasLayer
##   3. every frame:  $CompassHUD.heading_deg = CompassBar.heading_of(camera)
##      or call  $CompassHUD.bind_to(camera)  once and it follows by itself.

@export_group("Reading")
## 0 = north, 90 = east, 180 = south, 270 = west.
@export var heading_deg: float = 0.0:
	set(v):
		heading_deg = fposmod(v, 360.0)
		queue_redraw()
## How much of the circle the strip shows. PUBG uses roughly 90-120.
@export_range(30.0, 180.0) var fov_deg: float = 120.0:
	set(v):
		fov_deg = v
		queue_redraw()

@export_group("Look")
@export var panel_texture: Texture2D
@export var panel_color: Color = Color(0.05, 0.06, 0.08, 0.55)
@export var tick_color: Color = Color(0.92, 0.94, 0.96, 0.95)
@export var accent_color: Color = Color(1.0, 0.78, 0.25, 1.0)
@export var font: Font
@export var font_size: int = 13
@export var arrow_size: float = 22.0
@export var fade_edges: bool = true

@export_group("Cardinals")
@export var cardinal_north: Texture2D
@export var cardinal_east: Texture2D
@export var cardinal_south: Texture2D
@export var cardinal_west: Texture2D
## Change to ["N","E","S","W"] for an English HUD.
@export var cardinal_letters: PackedStringArray = PackedStringArray(["ش", "ق", "ج", "غ"])

var _bound: Node3D = null

func _ready() -> void:
	set_process(_bound != null)

## Follow a node's facing automatically (camera or player body).
func bind_to(node: Node3D) -> void:
	_bound = node
	set_process(node != null)
	heading_deg = heading_of(node)

func _process(_delta: float) -> void:
	if is_instance_valid(_bound):
		heading_deg = heading_of(_bound)

## Heading of any node, in the game convention north = -Z.
static func heading_of(node: Node3D) -> float:
	var fwd := -node.global_transform.basis.z
	return fposmod(rad_to_deg(atan2(fwd.x, -fwd.z)), 360.0)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if panel_texture:
		draw_texture_rect(panel_texture, Rect2(Vector2.ZERO, size), false, panel_color)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), panel_color, true)

	var px_per_deg := w / fov_deg
	var half := fov_deg * 0.5
	var f := font if font else ThemeDB.fallback_font

	var arrows := [cardinal_north, cardinal_east, cardinal_south, cardinal_west]
	var first := floor((heading_deg - half) / 5.0) * 5.0
	var d := first
	while d <= heading_deg + half:
		var rel := fposmod(d, 360.0)
		var x := w * 0.5 + (d - heading_deg) * px_per_deg
		var alpha := 1.0
		if fade_edges:
			alpha = clampf(1.0 - absf(x - w * 0.5) / (w * 0.5), 0.15, 1.0)
		var is_cardinal := is_equal_approx(fposmod(rel, 90.0), 0.0) or is_equal_approx(fposmod(rel, 90.0), 90.0)
		var is_major := is_equal_approx(fposmod(rel, 45.0), 0.0) or is_equal_approx(fposmod(rel, 45.0), 45.0)
		var is_medium := is_equal_approx(fposmod(rel, 15.0), 0.0) or is_equal_approx(fposmod(rel, 15.0), 15.0)

		var tick_h := 6.0
		var tick_w := 1.0
		var col := Color(tick_color, tick_color.a * alpha)
		if is_major:
			tick_h = 12.0
			tick_w = 2.0
		elif is_medium:
			tick_h = 9.0
		draw_line(Vector2(x, h - 4.0), Vector2(x, h - 4.0 - tick_h), col, tick_w)

		if is_cardinal:
			var idx := int(round(rel / 90.0)) % 4
			var tex: Texture2D = arrows[idx]
			var c := accent_color if idx == 0 else Color(tick_color, tick_color.a * alpha)
			if tex:
				var s := arrow_size
				draw_texture_rect(tex, Rect2(x - s * 0.5, 2.0, s, s), false, c)
			if cardinal_letters.size() > idx:
				var letter := cardinal_letters[idx]
				var lw := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				draw_string(f, Vector2(x - lw * 0.5, 2.0 + arrow_size + font_size), letter,
					HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
		elif is_medium:
			var txt := str(int(round(rel)) % 360)
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 1).x
			draw_string(f, Vector2(x - tw * 0.5, h - 8.0 - tick_h), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 1, Color(tick_color, tick_color.a * alpha * 0.85))
		d += 5.0

	# centre marker
	var cx := w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, h + 6.0), Vector2(cx - 6.0, h - 2.0), Vector2(cx + 6.0, h - 2.0)
	]), accent_color)
