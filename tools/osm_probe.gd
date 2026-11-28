extends SceneTree
# Prints named features (centroid lat/lon) and natural=water relations from an
# OSM XML file, to choose the play area. Usage: --script tools/osm_probe.gd -- file.osm
func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var p := XMLParser.new()
	p.open(path)
	var nodes := {}
	var cur_way := {}
	var in_way := false
	var in_rel := false
	var rel := {}
	var named: Array = []
	var cur_node := {}
	while p.read() == OK:
		if p.get_node_type() == XMLParser.NODE_ELEMENT:
			var n := p.get_node_name()
			if n == "node":
				var id := p.get_named_attribute_value("id")
				var ll := Vector2(float(p.get_named_attribute_value("lon")), float(p.get_named_attribute_value("lat")))
				nodes[id] = ll
				cur_node = {"ll": ll, "tags": {}}
				if p.is_empty():
					cur_node = {}
			elif n == "way":
				in_way = true
				cur_way = {"nd": [], "tags": {}}
			elif n == "relation":
				in_rel = true
				rel = {"id": p.get_named_attribute_value("id"), "tags": {}}
			elif n == "nd" and in_way:
				cur_way["nd"].append(p.get_named_attribute_value("ref"))
			elif n == "tag":
				var k := p.get_named_attribute_value("k")
				var v := p.get_named_attribute_value("v")
				if in_way: cur_way["tags"][k] = v
				elif in_rel: rel["tags"][k] = v
				elif not cur_node.is_empty(): cur_node["tags"][k] = v
		elif p.get_node_type() == XMLParser.NODE_ELEMENT_END:
			var n2 := p.get_node_name()
			if n2 == "node" and not cur_node.is_empty():
				var t: Dictionary = cur_node["tags"]
				if t.has("name") and (t.has("historic") or t.has("tourism") or t.has("amenity") and t["amenity"] == "place_of_worship" or t.has("place")):
					named.append("NODE %s @ %.5f,%.5f %s" % [t["name"], cur_node["ll"].y, cur_node["ll"].x, str(t.get("historic", t.get("tourism", t.get("place", ""))))])
				cur_node = {}
			elif n2 == "way":
				in_way = false
				var t2: Dictionary = cur_way["tags"]
				if t2.has("name") and not t2.has("highway"):
					var c := Vector2.ZERO
					var k2 := 0
					for r in cur_way["nd"]:
						if nodes.has(r):
							c += nodes[r]; k2 += 1
					if k2 > 0:
						c /= k2
						named.append("WAY %s @ %.5f,%.5f %s" % [t2["name"], c.y, c.x, str(t2.get("building", t2.get("natural", t2.get("leisure", t2.get("historic", "")))))])
			elif n2 == "relation":
				in_rel = false
				if rel["tags"].get("natural", "") == "water" or rel["tags"].has("water"):
					named.append("REL water id=%s name=%s" % [rel["id"], rel["tags"].get("name", "")])
	for s in named:
		print(s)
	quit()
