extends RefCounted
class_name ParachuteModel

# Ram-air parachute: one continuous arched wing with an airfoil section,
# open cell intakes, rib seams, two-tone stripes, suspension line cascade,
# risers and brake toggles. Same contract as the old rig: root node with a
# "CanopyPivot" child (also stored as meta "canopy") at harness height.

const SPAN := 4.3          # tip to tip (m)
const CHORD := 1.7         # leading to trailing edge
const ARCH := 0.62         # how far the tips drop below the centre
const CELLS := 9
const TOP_Y := 2.62        # canopy centre height above the harness
const N_SPAN := 36
const N_CHORD := 14

static func _arc_y(x: float) -> float:
	var u := x / (SPAN * 0.5)
	return TOP_Y - ARCH * u * u

static func _thick(t: float) -> float:
	# t: 0 = leading edge, 1 = trailing edge.
	return 0.26 * sqrt(maxf(t, 0.0)) * (1.0 - t) * 1.6

static func build(primary: Color, secondary: Color) -> Node3D:
	var root := Node3D.new()
	var pivot := Node3D.new()
	pivot.name = "CanopyPivot"
	pivot.position = Vector3(0.0, 1.42, 0.0)
	root.add_child(pivot)

	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.62
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.06, 0.08)
	dark.roughness = 0.9
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.88, 0.90, 0.92)
	line_mat.roughness = 0.6
	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = Color(0.13, 0.14, 0.16)
	strap_mat.roughness = 0.75
	var toggle_mat := StandardMaterial3D.new()
	toggle_mat.albedo_color = Color(0.96, 0.56, 0.12)
	toggle_mat.roughness = 0.4

	# ---- wing surfaces ----
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell_w := SPAN / float(CELLS)
	var pt := func(i: int, j: int, top: bool) -> Vector3:
		var x := -SPAN * 0.5 + SPAN * float(i) / float(N_SPAN)
		var t := float(j) / float(N_CHORD)
		var z := -CHORD * 0.5 + CHORD * t
		var th: float = _thick(t)
		# Cell "pillows": surfaces pinch slightly at every rib.
		var cell_u := fposmod((x + SPAN * 0.5) / cell_w, 1.0)
		var pillow := sin(cell_u * PI) * 0.035
		var y: float = _arc_y(x) + (th * 0.72 + pillow if top else -th * 0.28 - pillow * 0.5)
		# Tips curl down (anhedral follows the arc) and the wing narrows.
		var taper := 1.0 - 0.18 * pow(absf(x) / (SPAN * 0.5), 3.0)
		return Vector3(x, y, z * taper)
	var col_at := func(i: int) -> Color:
		var x := -SPAN * 0.5 + SPAN * (float(i) + 0.5) / float(N_SPAN)
		var cell := int(floor((x + SPAN * 0.5) / cell_w))
		var c: Color = primary if (cell == CELLS / 2 or cell == 0 or cell == CELLS - 1 or cell % 3 == 1) else secondary
		return c
	for top in [true, false]:
		for i in N_SPAN:
			var c: Color = col_at.call(i)
			if not top:
				c = c.darkened(0.25)
			for j in N_CHORD:
				var a: Vector3 = pt.call(i, j, top)
				var b: Vector3 = pt.call(i + 1, j, top)
				var cc: Vector3 = pt.call(i + 1, j + 1, top)
				var d: Vector3 = pt.call(i, j + 1, top)
				for v in [a, b, cc, a, cc, d]:
					st.set_color(c)
					st.add_vertex(v)
	# Wing tips (stabilisers) close the outer cells.
	for side in [0, N_SPAN]:
		var c2: Color = col_at.call(mini(side, N_SPAN - 1))
		for j in N_CHORD:
			var a2: Vector3 = pt.call(side, j, true)
			var b2: Vector3 = pt.call(side, j + 1, true)
			var c3: Vector3 = pt.call(side, j + 1, false)
			var d2: Vector3 = pt.call(side, j, false)
			for v in [a2, b2, c3, a2, c3, d2]:
				st.set_color(c2)
				st.add_vertex(v)
	st.generate_normals()
	var wing := MeshInstance3D.new()
	wing.name = "Wing"
	wing.mesh = st.commit()
	wing.material_override = cloth
	pivot.add_child(wing)

	# ---- dark open intakes + rib seams ----
	var dk := SurfaceTool.new()
	dk.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N_SPAN:
		var a3: Vector3 = pt.call(i, 1, true)
		var b3: Vector3 = pt.call(i + 1, 1, true)
		var c4: Vector3 = pt.call(i + 1, 1, false)
		var d3: Vector3 = pt.call(i, 1, false)
		var off := Vector3(0, 0, -0.004)
		for v in [a3, b3, c4, a3, c4, d3]:
			dk.add_vertex(v + off)
	for k in range(1, CELLS):
		var x := -SPAN * 0.5 + cell_w * k
		var i2 := int(round((x + SPAN * 0.5) / SPAN * N_SPAN))
		for j in N_CHORD:
			var p0: Vector3 = pt.call(i2, j, true) + Vector3(0, 0.004, 0)
			var p1: Vector3 = pt.call(i2, j + 1, true) + Vector3(0, 0.004, 0)
			var w := Vector3(0.012, 0, 0)
			for v in [p0 - w, p0 + w, p1 + w, p0 - w, p1 + w, p1 - w]:
				dk.add_vertex(v)
	dk.generate_normals()
	var dmi := MeshInstance3D.new()
	dmi.mesh = dk.commit()
	dmi.material_override = dark
	pivot.add_child(dmi)

	# ---- lines, risers, toggles (one merged mesh per material) ----
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var straps := SurfaceTool.new()
	straps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_cord := func(s: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
		var L := a.distance_to(b)
		if L < 0.01:
			return
		var cy := CylinderMesh.new()
		cy.top_radius = r
		cy.bottom_radius = r
		cy.height = L
		cy.radial_segments = 5
		cy.rings = 1
		var dir := (a - b).normalized()
		s.append_from(cy, 0, Transform3D(Basis(Quaternion(Vector3.UP, dir)), (a + b) * 0.5))
	for sx in [-1.0, 1.0]:
		var shoulder := Vector3(sx * 0.15, 0.0, 0.0)
		var split := Vector3(sx * 0.34, 0.80, 0.0)
		add_cord.call(straps, split, shoulder, 0.02)
		# Cascade: line groups from every second rib, front / middle / rear.
		for k in range(0, CELLS + 1, 2):
			var x2 := -SPAN * 0.5 + cell_w * k
			if signf(x2 + 0.0001) != sx and absf(x2) > 0.01:
				continue
			var i3 := int(round((x2 + SPAN * 0.5) / SPAN * N_SPAN))
			for j2 in [2, 6, 10]:
				add_cord.call(lines, pt.call(i3, j2, false), split, 0.006)
		var hand := Vector3(sx * 0.26, 0.42, 0.14)
		add_cord.call(lines, pt.call(N_SPAN if sx > 0 else 0, N_CHORD, false), hand, 0.006)
		var tg := CylinderMesh.new()
		tg.top_radius = 0.02
		tg.bottom_radius = 0.02
		tg.height = 0.1
		tg.radial_segments = 6
		var tmi := MeshInstance3D.new()
		tmi.mesh = tg
		tmi.material_override = toggle_mat
		tmi.position = hand
		pivot.add_child(tmi)
	var lmi := MeshInstance3D.new()
	lmi.mesh = lines.commit()
	lmi.material_override = line_mat
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(lmi)
	var smi := MeshInstance3D.new()
	smi.mesh = straps.commit()
	smi.material_override = strap_mat
	pivot.add_child(smi)

	root.set_meta("canopy", pivot)
	return root
