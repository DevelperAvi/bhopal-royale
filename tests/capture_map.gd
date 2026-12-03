extends SceneTree
# Windowed: loads the real Old Bhopal world and screenshots fixed viewpoints.
#   godot --path . --resolution 1600x720 --script res://tests/capture_map.gd -- <out_dir>
const SHOTS := [
	["m0_top_oldcity", Vector3(330, 70, 60.5), Vector3(330, 0, 60)],
	["m0b_top_minarets", Vector3(-330, 70, -273.5), Vector3(-330, 0, -273)],
	["m1_aerial_lake", Vector3(-560, 230, 640), Vector3(60, 0, -60)],
	["m2_aerial_city", Vector3(640, 200, 520), Vector3(0, 0, -40)],
	["m3_taj", Vector3(-250, 22, -190), Vector3(-385, 22, -273)],
	["m4_raja_bhoj", Vector3(-338, 6, 418), Vector3(-357, 7, 442)],
	["m5_moti_masjid", Vector3(230, 22, 470), Vector3(299, 10, 549)],
	["m6_jama_masjid", Vector3(500, 20, 140), Vector3(565, 12, 202)],
	["m7_street", Vector3(330, 2.2, 140), Vector3(330, 3, 60)],
	["m8_sadar_manzil", Vector3(20, 14, 320), Vector3(59, 6, 377)],
	# Zone 6: royal quadrangle round Iqbal Maidan
	["z6_aerial", Vector3(-40, 95, 660), Vector3(170, 0, 470)],
	["z6_sadar", Vector3(95, 7, 425), Vector3(59, 7, 377)],
	["z6_shaukat", Vector3(134, 7, 508), Vector3(90, 7, 524)],
	["z6_gauhar", Vector3(55, 38, 615), Vector3(96, 4, 567)],
	["z6_sheesh", Vector3(162, 7, 492), Vector3(206, 7, 457)],
	["z6_moti", Vector3(372, 7, 556), Vector3(299, 9, 549)],
	["z6_maidan", Vector3(104, 1.8, 478), Vector3(196, 3, 522)],
	["z6_street_sadar", Vector3(2, 1.8, 352), Vector3(150, 3, 458)],
	["z6_street_ns", Vector3(244, 1.8, 330), Vector3(246, 3, 450)],
	# Zone 1: Taj-ul-Masajid + talabs
	["z1_taj_gate", Vector3(-262, 13, -276), Vector3(-377, 18, -273)],
	["z1_taj_aerial", Vector3(-230, 85, -140), Vector3(-385, 10, -290)],
	["z1_taj_court", Vector3(-345, 3.2, -300), Vector3(-430, 18, -265)],
	["z1_talab", Vector3(-325, 12, -350), Vector3(-470, 0, -480)],
	# Zone 5: Chowk bazaar (Jama Masjid, Azad Market, Ibrahimpura)
	["z5_top", Vector3(560, 110, 200.5), Vector3(560, 0, 200)],
	["z5_aerial", Vector3(700, 90, 300), Vector3(565, 5, 200)],
	["z5_jama_front", Vector3(557, 2.2, 150), Vector3(566, 9, 202)],
	["z5_jama_east", Vector3(612, 2.2, 232), Vector3(590, 4, 204)],
	["z5_jama_court", Vector3(575, 9, 214), Vector3(540, 12, 200)],
	["z5_azad", Vector3(557, 1.9, 150), Vector3(557, 3, 60)],
	["z5_ibrahimpura", Vector3(560, 1.9, 330), Vector3(565, 7, 230)],
	# Zone 4: Peer Gate + Peetal Nagri (city centre)
	["z4_top", Vector3(330, 75, 120.5), Vector3(330, 0, 120)],
	["z4_gate_west", Vector3(64.6, 2.0, 280.8), Vector3(93.2, 6, 289.9)],
	["z4_gate_east", Vector3(115, 2.0, 297), Vector3(93.2, 6, 289.9)],
	["z4_gate_aerial", Vector3(60, 35, 330), Vector3(95, 6, 290)],
	["z4_peetal", Vector3(329, 2.0, 137), Vector3(342, 3, 108)],
	# Zone 2: Aliganj + Jumerati (north, Hamidia Road)
	["z2_cinema", Vector3(481, 2.0, -628), Vector3(474, 7, -606)],
	["z2_cinema_aerial", Vector3(515, 30, -640), Vector3(470, 5, -598)],
	["z2_hamidia", Vector3(430, 1.9, -636), Vector3(500, 3, -615)],
	["z2_aliganj", Vector3(257, 1.9, -258), Vector3(275, 3, -337)],
	["z2_jumerati", Vector3(518, 1.9, -180), Vector3(531, 3, -252)],
	["z2_aerial", Vector3(420, 90, -150), Vector3(380, 0, -320)],
	# Zone 3: Gandhi Medical College + Hamidia Hospital campus (west)
	["z3_aerial", Vector3(-320, 70, 120), Vector3(-440, 0, 210)],
	["z3_hospital_road", Vector3(-395, 1.9, 274), Vector3(-460, 5, 252)],
	["z3_campus", Vector3(-560, 12, 120), Vector3(-470, 3, 180)],
	# Zone 7: Upper Lake shore (VIP Road, Raja Bhoj statue)
	["z7_aerial", Vector3(-250, 60, 330), Vector3(-380, 0, 440)],
	["z7_statue", Vector3(-343, 9, 418), Vector3(-357, 13, 442)],
	["z7_statue_lake", Vector3(-375, 2.5, 492), Vector3(-357, 11, 442)],
	["z7_promenade", Vector3(-470, 1.9, 372), Vector3(-357, 6, 442)],
	["z7_vip_road", Vector3(-560, 1.9, 330), Vector3(-430, 3, 380)],
]
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Tester")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var t0 := Time.get_ticks_msec()
	while true:
		var gm: Node = current_scene.get_node_or_null("GameManager") if current_scene else null
		if gm and gm.get("world_ready"):
			break
		await process_frame
	print("WORLD ready after %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for mi in current_scene.find_children("chunk_*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mi
		print("CHUNKDBG ", m3.get_path(), " vis=", m3.is_visible_in_tree(), " range=", m3.visibility_range_end, " ovr=", m3.get_surface_override_material(0), " layers=", m3.layers)
		break
	print("CHUNKDBG count=", current_scene.find_children("chunk_*", "MeshInstance3D", true, false).size())
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var we: WorldEnvironment = current_scene.get_node_or_null("WorldEnvironment")
	if we:
		var e: Environment = we.environment
		print("FOGDBG mode=", e.fog_mode, " begin=", e.fog_depth_begin, " end=", e.fog_depth_end, " curve=", e.fog_depth_curve, " dens=", e.fog_density, " aerial=", e.fog_aerial_perspective)
	var cam := Camera3D.new()
	cam.far = 2500.0
	cam.fov = 70.0
	current_scene.add_child(cam)
	cam.make_current()
	var p := current_scene.get_node_or_null("Player")
	if p:
		p.set_process(false)
		p.set_physics_process(false)
	if OS.get_environment("CHUNKS_ONLY") != "":
		for nn in current_scene.find_children("map_osm_buildings", "", true, false):
			(nn as Node3D).visible = false
		for nn in current_scene.find_children("EnterableBuilding*", "", true, false):
			(nn as Node3D).visible = false
	if OS.get_environment("NO_CHUNKS") != "":
		for nn in current_scene.find_children("BuildingChunks", "", true, false):
			(nn as Node3D).visible = false
		var ind := current_scene.find_children("map_osm_buildings", "", true, false)
		print("INDDBG nodes=", ind.size(), " kids=", (ind[0] as Node).get_child_count() if ind.size() > 0 else -1, " vis=", (ind[0] as Node3D).is_visible_in_tree() if ind.size() > 0 else false)
		if ind.size() > 0:
			for k in 3:
				var ch: Node = (ind[0] as Node).get_child(k)
				print("INDDBG ", ch.name, " ", ch.get_class(), " pos=", (ch as Node3D).global_position, " vis=", (ch as Node3D).visible, " range=", ch.get("visibility_range_end"))
	var only := OS.get_cmdline_user_args().size() > 1
	for s in SHOTS:
		if only and not String(s[0]).begins_with(OS.get_cmdline_user_args()[1]):
			continue
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		for i in 20:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png(out.path_join(String(s[0]) + ".png"))
		print("SHOT ", s[0])
	quit()
