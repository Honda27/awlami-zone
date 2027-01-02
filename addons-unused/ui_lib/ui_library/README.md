# UI library — ready-made, nothing hand-drawn

Four libraries plus a compass built from Kenney sprites. Copy the folders into
`res://` exactly as they are; the paths inside the scenes assume that.

## 1. gloot — inventory / equipment (MIT)
`addons/gloot/` · 38 GDScript files · https://github.com/peter-kish/gloot
The complete inventory system for Godot 4: item stacks, grids, constraints,
equipment slots, and its own UI controls (`addons/gloot/ui/`).
**Install:** copy `addons/gloot` into `res://addons/`, then Project Settings →
Plugins → enable **gloot**. Verified here: all 25 runtime scripts load in Godot
4.4 with zero errors. The 13 editor-only scripts need a full editor session
(their `.tscn` preloads do not exist in a headless run) — that is normal.

## 2. Minimap — 3D top-down map (MIT)
`minimap/MinimapSystem.gd` + `MinimapSystem.tscn` · https://github.com/mujtaba-io/godot-3d-minimap
**Install:** drop the `minimap/` folder in, instance `MinimapSystem.tscn` inside
your HUD CanvasLayer, and point it at the player node in the inspector.

## 3. Kenney Game Icons — 420 icons (CC0)
`icons/kenney_game_icons/{black,white}/{1x,2x}/` — 105 icons in 4 variants:
pause, play, gear, target, trophy, signal, arrows, zoom, map, trash, locked,
warning, checkmark and so on. Plus `icons/kenney-icon-font.ttf`, the same icons
as a font (scalable, one file, colour by `modulate`).
Source: https://kenney.nl/assets/game-icons (CC0).

## 4. Compass bar — `compass_hud/` (Kenney sprites + 100 lines of layout)
`compass_bar.gd`, `compass_hud.tscn`, `assets/` (the four cardinal arrows and the
flat panel, extracted from the Kenney UI pack already inside the project).
**Install:**
1. copy `compass_hud/` into `res://`
2. add `compass_hud.tscn` to the HUD CanvasLayer
3. in the HUD script: `$CompassHUD.bind_to(player_camera)` once — it follows by
   itself, or set `heading_deg` yourself every frame.

Shows: a strip covering `fov_deg` (default 120°) of the circle, ticks every 5°,
bigger ticks every 15°, cardinal arrows with letters every 90°, degree numbers,
a highlighted north arrow and a centre marker. Letters default to **ش ق ج غ**;
set `cardinal_letters` to `["N","E","S","W"]` for English.

**Why a script and not a download:** there is no ready-made Godot 4 compass HUD
with a permissive licence — the Godot Asset Library returns 0 results for
"compass", GitHub has none, and itch sells them only inside paid kits. So the
*art* is Kenney (already in the project) and only the strip layout is code, which
is what any HUD does. Everything else in this folder is a library.

## What is NOT here
Full menu screens (start / settings / end-of-match) as ready scenes — searched,
nothing free and complete turned up. Next step if wanted: Kenney's UI Pack scenes
assembled into those three screens, or a paid kit.
