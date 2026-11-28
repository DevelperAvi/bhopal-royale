extends SceneTree
# Which pre-match screen is visible over time for a brand-new player (no input)?
func _init() -> void:
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", false)
		prof.set("player_name", "")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var flow: Node = null
	var last := ""
	for i in 2400:
		await process_frame
		if flow == null:
			flow = main.find_child("*", true, false) if false else null
			for n in main.get_tree().root.find_children("*", "CanvasLayer", true, false):
				if n is AppFlow:
					flow = n
		if flow:
			var vis := ""
			for k in ["_splash", "_permission", "_login", "_lobby", "_loading"]:
				var c: Control = flow.get(k)
				if c and c.visible:
					vis = k
			if i % 120 == 0:
				print("FLOW t=%.0fs progress=%.2f text=%s" % [i / 60.0, float(flow.get("_ext_shown")), str(flow.get("_ext_text"))])
			if vis != last:
				print("FLOW t=%.1fs screen=%s" % [i / 60.0, vis])
				last = vis
	quit()
