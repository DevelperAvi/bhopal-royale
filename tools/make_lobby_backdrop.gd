extends SceneTree
# Bakes the lobby's photographic backdrop from an equirectangular panorama
# (Poly Haven "hangar_interior", CC0 — tonemapped JPG). It renders a normal
# pinhole-camera view that matches the lobby's 3D preview camera, so the 3D
# fighter / vehicle composite over it with the same horizon and perspective.
#
#   godot --headless --script res://tools/make_lobby_backdrop.gd -- \
#       --in=<panorama.jpg> --out=res://assets/lobby/hangar_backdrop.jpg \
#       [--yaw=0] [--pitch=-5.5] [--vfov=44] [--w=2400] [--h=1076] [--soft=0.08]
#
# yaw/pitch in degrees (yaw 0 = panorama centre); --soft is a small angular
# blur in degrees that reads as camera depth of field behind the stage.

func _init() -> void:
	var o := {"in": "", "out": "res://assets/lobby/hangar_backdrop.jpg", "yaw": "0", "pitch": "-5.5",
		"vfov": "44", "w": "2400", "h": "1076", "soft": "0.08", "exposure": "1.0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.trim_prefix("--").split("=", true, 1)
			o[kv[0]] = kv[1]
	var src := Image.load_from_file(o["in"])
	if src == null or src.is_empty():
		push_error("cannot read panorama " + o["in"])
		quit(1)
		return
	src.convert(Image.FORMAT_RGB8)
	var sw := src.get_width()
	var sh := src.get_height()
	var w := int(o["w"])
	var h := int(o["h"])
	var yaw := deg_to_rad(float(o["yaw"]))
	var pitch := deg_to_rad(float(o["pitch"]))
	var tan_v := tan(deg_to_rad(float(o["vfov"])) * 0.5)
	var tan_h := tan_v * float(w) / float(h)
	var soft := deg_to_rad(float(o["soft"]))
	var expo := float(o["exposure"])
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	# 5-tap angular kernel (centre + 4) for the soft depth-of-field look.
	var taps := [Vector2.ZERO, Vector2(soft, 0), Vector2(-soft, 0), Vector2(0, soft), Vector2(0, -soft)]
	var data := src.get_data()
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var ny := 1.0 - 2.0 * (float(y) + 0.5) / float(h)
		for x in w:
			var nx := 2.0 * (float(x) + 0.5) / float(w) - 1.0
			var acc := Vector3.ZERO
			for t in taps:
				var d := rot * Vector3(nx * tan_h + t.x, ny * tan_v + t.y, -1.0).normalized()
				var lon := atan2(d.x, -d.z)
				var lat := asin(clampf(d.y, -1.0, 1.0))
				var u := (0.5 + lon / TAU) * float(sw)
				var v := (0.5 - lat / PI) * float(sh)
				var ix := int(u) % sw
				var iy := clampi(int(v), 0, sh - 1)
				var i := (iy * sw + ix) * 3
				acc += Vector3(data[i], data[i + 1], data[i + 2])
			acc = acc / (float(taps.size()) * 255.0) * expo
			out.set_pixel(x, y, Color(minf(acc.x, 1.0), minf(acc.y, 1.0), minf(acc.z, 1.0)))
	var path: String = o["out"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	out.save_jpg(ProjectSettings.globalize_path(path), 0.9)
	print("BACKDROP saved %s (%dx%d)" % [path, w, h])
	quit()
