# Shooter HUD — Kenney UI Pack (CC0)

Source: https://kenney.nl/assets/ui-pack (mirror used: https://github.com/lpfd/kenney-uipack).
Licence: CC0 1.0. Fonts: Kenney Future / Kenney Future Narrow, same licence.
Total: **192,263 bytes** across 43 files (limit was 2 MB).

| folder | file | bytes | pixels |
|---|---|---|---|
| bars | barBack_horizontalLeft.png | 238 | 9x18 |
| bars | barBack_horizontalMid.png | 145 | 18x18 |
| bars | barBack_horizontalRight.png | 234 | 9x18 |
| bars | barBlue_horizontalLeft.png | 341 | 9x18 |
| bars | barBlue_horizontalMid.png | 162 | 18x18 |
| bars | barBlue_horizontalRight.png | 335 | 9x18 |
| bars | barGreen_horizontalMid.png | 161 | 18x18 |
| bars | barRed_horizontalLeft.png | 342 | 9x18 |
| bars | barRed_horizontalMid.png | 161 | 18x18 |
| bars | barRed_horizontalRight.png | 337 | 9x18 |
| crosshairs | crosshair_a.png | 954 | 60x60 |
| crosshairs | crosshair_b.png | 942 | 56x56 |
| crosshairs | crosshair_c.png | 488 | 60x60 |
| crosshairs | crosshair_color_a.png | 955 | 60x60 |
| crosshairs | crosshair_color_b.png | 942 | 56x56 |
| crosshairs | crosshair_color_c.png | 488 | 60x60 |
| crosshairs | crosshair_color_d.png | 393 | 56x56 |
| crosshairs | crosshair_d.png | 393 | 56x56 |
| panels | panel_glass.png | 524 | 128x128 |
| panels | panel_glass_notch_bl.png | 670 | 128x128 |
| panels | panel_glass_notch_br.png | 689 | 128x128 |
| panels | panel_glass_notch_tl.png | 665 | 128x128 |
| panels | panel_glass_notch_tr.png | 680 | 128x128 |
| panels | panel_glass_notches.png | 840 | 128x128 |
| panels | panel_glass_notches_top.png | 689 | 128x128 |
| panels | panel_glass_screws.png | 613 | 128x128 |
| panels | panel_glass_tab.png | 663 | 128x128 |
| panels | panel_glass_tab_blade.png | 980 | 128x128 |
| icons | audioOn.png | 15,232 | 50x50 |
| icons | cart.png | 15,190 | 50x50 |
| icons | gear.png | 15,475 | 50x50 |
| icons | home.png | 15,069 | 50x50 |
| icons | icon_circle.png | 466 | 32x32 |
| icons | icon_cross.png | 516 | 36x36 |
| icons | minimap_arrow_a.png | 407 | 32x32 |
| icons | minimap_arrow_b.png | 323 | 32x32 |
| icons | minimap_arrow_c.png | 265 | 24x32 |
| icons | minimap_arrow_d.png | 317 | 32x32 |
| icons | musicOn.png | 15,197 | 50x50 |
| icons | pause.png | 15,015 | 50x50 |
| icons | target.png | 15,427 | 50x50 |
| fonts | kenney_future.ttf | 34,160 | - |
| fonts | kenney_future_narrow.ttf | 34,180 | - |

## Scenes (verified in Godot 4.4, 0 errors)

| scene | contains | verification |
|---|---|---|
| `hud.tscn` | crosshair · hitmarker · health bar (red) · armour bar (blue) · ammo `30 / 120` in Kenney Future 64 px | loads: 2 TextureProgressBar, 3 Label, 2 TextureRect |
| `killfeed.tscn` | glass panel + killer name + red X + victim name | loads |
| `damage_indicator.tscn` | 4 red arrows (front/right/back/left) rotated around the screen | loads |

## What each requirement maps to

| asked for | file |
|---|---|
| health bar | `bars/barBack_horizontal*` + `bars/barRed_horizontal*` (9-slice) |
| armour bar | `bars/barBack_horizontal*` + `bars/barBlue_horizontal*` |
| ammo counter | `hud.tscn` → `Ammo/Mag` + `Ammo/Reserve` labels, `fonts/kenney_future.ttf` 64 px |
| crosshairs (dot · circle · 4 lines) | `crosshairs/crosshair_a..d` + `crosshair_color_a..d` (60 px) |
| hitmarker | `hud.tscn` → `HitMarker` (crosshair_color_a tinted red, hidden by default) |
| kill marker | `icons/icon_cross.png` |
| kill feed | `killfeed.tscn` + `panels/panel_glass.png` |
| map · bag · settings · sound | `icons/` — `home` · `cart` · `gear` · `audioOn` · `musicOn` · `pause` · `target` |
| damage direction | `damage_indicator.tscn` + `icons/minimap_arrow_a.png` |
| result screen | `ui_library/menus/menu_end.tscn` (delivered earlier) |

## Wiring

```gdscript
# health / armour
$HUD/Vitals/Health.value = player.health          # 0..100, bar is red
$HUD/Vitals/Armor.value  = player.armor           # 0..100, bar is blue
# ammo
$HUD/Ammo/Mag.text = str(weapon.mag)
$HUD/Ammo/Reserve.text = str(weapon.reserve)
# hitmarker: show for 0.12 s on hit
$HUD/HitMarker.visible = true
await get_tree().create_timer(0.12).timeout
$HUD/HitMarker.visible = false
# damage direction: pass the world angle of the hit, show the matching arrow
```

## Honest gaps
- No microphone icon in any free Kenney set — the closest is `audioOn`; a mic icon
  has to come from the icon font or be skipped.
- Weapon icons for the ammo counter are not sprites: render them from the 3D
  weapon GLBs (the studio can do this in one line with a SubViewport), or use
  `target.png` as a placeholder.