extends SceneTree
# Headless perf probe: starts a real match (bots, loot, vehicles), drops the
# player at the Old City bench spot and averages process / physics time.
func _init() -> void:
	var prof: Node = root.get_node_or_null("PlayerProfile")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var gm: Node = null
	while gm == null or not gm.get("world_ready"):
		gm = current_scene.get_node_or_null("GameManager") if current_scene else null
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is AppFlow:
			n.call("_launch_match_now")
	for i in 120:
		await physics_frame
	var p: Node3D = current_scene.get_node("Player")
	if p.has_method("force_eject_from_plane"):
		p.call("force_eject_from_plane")
	p.global_position = Vector3(330, 2, 60)
	for i in 120:
		await physics_frame
	var phys := 0.0
	var proc := 0.0
	var n := 0
	for i in 600:
		await physics_frame
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		n += 1
	print("PERFPROBE phys=%.2fms proc=%.2fms nodes=%d bodies=%d" % [phys / n * 1000.0, proc / n * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	var measure := func(label: String) -> void:
		for i in 60:
			await physics_frame
		var ph := 0.0
		var pr := 0.0
		for i in 300:
			await physics_frame
			ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			pr += Performance.get_monitor(Performance.TIME_PROCESS)
		print("PERFPROBE %-34s phys=%.2fms proc=%.2fms" % [label, ph / 300.0 * 1000.0, pr / 300.0 * 1000.0])
	if OS.get_environment("PROBE_PROC") != "":
		var groups := {}
		for nd in root.find_children("*", "", true, false):
			if nd.is_processing():
				var k2: String = str(nd.get_script().resource_path.get_file()) if nd.get_script() else nd.get_class()
				if not groups.has(k2):
					groups[k2] = []
				(groups[k2] as Array).append(nd)
		var counts := {}
		for k3 in groups:
			counts[k3] = (groups[k3] as Array).size()
		print("PERFPROBE processing: ", counts)
		for k4 in groups:
			for nd2 in groups[k4]:
				nd2.set_process(false)
			await measure.call("_process off: " + k4)
			for nd3 in groups[k4]:
				if is_instance_valid(nd3):
					nd3.set_process(true)
	if OS.get_environment("PROBE_LATE") != "":
		for i in 1800:
			await physics_frame
		await measure.call("30 s later (all on)")
		var bcount := current_scene.get_tree().get_nodes_in_group("bot").size()
		print("PERFPROBE bots alive=", bcount, " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " crates=", current_scene.get_tree().get_nodes_in_group("loot_crate").size())
	if OS.get_environment("PROBE_SPLIT") != "":
		for b in current_scene.get_tree().get_nodes_in_group("bot"):
			b.set_physics_process(false)
		await measure.call("bots physics off")
		for v in current_scene.get_tree().get_nodes_in_group("vehicle"):
			v.set_physics_process(false)
		await measure.call("+ vehicles off")
		p.set_physics_process(false)
		await measure.call("+ player off")
		var others := {}
		for nd in current_scene.find_children("*", "", true, false):
			if nd.is_physics_processing():
				var k: String = str(nd.get_script().resource_path.get_file()) if nd.get_script() else nd.get_class()
				others[k] = int(others.get(k, 0)) + 1
		print("PERFPROBE still physics-processing: ", others)
	quit()
