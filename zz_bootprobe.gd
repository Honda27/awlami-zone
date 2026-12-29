extends Node
# قياس أول شاشة في مسار اللعب العادي — أداة مؤقتة.
func _ready() -> void:
	# ٢٩-١٢: كان بلا شرط — بيقفل اللعبة بعد ٢٤ فريم في أي رن. ده كان بيقتل كل كادر وكل رن رندر.
	if not OS.get_cmdline_user_args().has("--bootprobe"):
		return
	_run.call_deferred()

func _run() -> void:
	for _i in 24:
		await get_tree().process_frame
	var root := get_tree().root
	var menu: Node = root.get_node_or_null("Main/Menu")
	if menu == null:
		for n in root.find_children("*", "Node", true, false):
			if String(n.name) == "Menu":
				menu = n
				break
	var src := "none"
	if menu != null:
		var scr = menu.get_script()
		src = String(scr.resource_path) if scr != null else "no_script"
	var all_nodes := root.find_children("*", "", true, false).size()
	var controls := root.find_children("*", "Control", true, false).size()
	var labels := 0
	for n in root.find_children("*", "Label", true, false):
		if (n as Label).is_visible_in_tree():
			labels += 1
	var flat := 0
	for n in root.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc != null and String(sc.resource_path).contains("lobby_flat"):
			flat += 1
	print("BOOT_SCREEN menu_exists=", menu != null, " source=", src, " args=", OS.get_cmdline_user_args())
	print("BOOT_COUNT nodes=", all_nodes, " controls=", controls, " visible_labels=", labels, " lobby_flat_nodes=", flat)
	get_tree().quit()
