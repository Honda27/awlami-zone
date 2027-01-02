extends SceneTree

func _init() -> void:
	var base := "http://nl-ams04.altare.global:30957/nakama"
	var h := HTTPRequest.new()
	h.timeout = 8.0
	get_root().add_child(h)
	await process_frame
	var err := h.request(base + "/")
	print("NK_TEST start err=", err)
	var r = await h.request_completed
	print("NK_TEST result=", r[0], " code=", r[1], " body=", str(r[3]).substr(0, 80))
	quit(0)
