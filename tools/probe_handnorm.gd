extends SceneTree
# 26-12: إثبات إن التطبيع بيلقط كل أنماط أسماء العظام — من غير أي رندر.
func _init() -> void:
	var R = preload("res://scripts/rig.gd")
	var cases := ["Bip01 R Hand", "mixamorig:RightHand", "mixamorig_RightHand", "RightHand", "hand_r", "Socket_Hand_R", "Socket_Hand_L", "socket_hand_r",
		"Bip01 L Hand", "mixamorig:LeftHand", "hand_l", "Hips", "Bip01 R UpperArm"]
	for nm in cases:
		print("HANDNORM '", nm, "' -> right=", R._side_ok(nm, true), " left=", R._side_ok(nm, false), " norm=", R._norm_bone(nm))
	quit()
