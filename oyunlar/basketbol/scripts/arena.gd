class_name Arena
extends Node3D
## Stadium around the court: stepped stands with seats, a 3D crowd that cheers,
## a hanging scoreboard, roof lights, ad boards, scorer's table and benches.
## Crowd and seats use MultiMesh so thousands of fans cost only a few draw calls.

const ROW_RISE := 0.42
const ROW_DEPTH := 0.82
const SEAT_GAP := 0.56
const FILL := 0.86

var _fan_mats: Array[ShaderMaterial] = []
var _excite := 0.0
var _board_home: Label3D
var _board_info: Array[Label3D] = []
var _font: Font

const FAN_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float excite = 0.0;
uniform float idle = 0.03;
varying vec3 col;
void vertex() {
	col = COLOR.rgb;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float lazy = sin(TIME * 1.3 + ph) * idle;
	float jump = max(sin(TIME * 9.0 + ph * 3.0), 0.0) * 0.28 * excite * INSTANCE_CUSTOM.y;
	VERTEX.y += lazy + jump;
	// Raised arms (top of the mesh) wave sideways when excited.
	if (VERTEX.y > 1.0) {
		VERTEX.x += sin(TIME * 7.0 + ph) * 0.12 * excite * INSTANCE_CUSTOM.y;
	}
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
"""

func build() -> void:
	_font = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	var shirt_palette: Array[Color] = [
		Color(0.95, 0.47, 0.1), Color(0.95, 0.47, 0.1), Color(0.13, 0.33, 0.66), Color(0.13, 0.33, 0.66),
		Color(0.95, 0.95, 0.95), Color(0.12, 0.12, 0.14), Color(0.8, 0.15, 0.15), Color(0.95, 0.8, 0.2),
		Color(0.2, 0.6, 0.35), Color(0.55, 0.3, 0.7), Color(0.45, 0.45, 0.5),
	]
	var skins: Array[Color] = [
		Color(0.96, 0.8, 0.68), Color(0.87, 0.67, 0.5), Color(0.68, 0.48, 0.34),
		Color(0.45, 0.3, 0.2), Color(0.3, 0.2, 0.14),
	]
	# Each section: origin at front-centre of the lowest row, facing -Z locally toward the court.
	var sections := [
		{"pos": Vector3(0, 0, 10.3), "rot": 0.0, "width": 30.0, "rows": 12},
		{"pos": Vector3(0, 0, -10.3), "rot": PI, "width": 30.0, "rows": 12},
		{"pos": Vector3(16.8, 0, 0), "rot": PI / 2, "width": 17.0, "rows": 9},
		{"pos": Vector3(-16.8, 0, 0), "rot": -PI / 2, "width": 17.0, "rows": 9},
	]
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.16, 0.17, 0.22)
	step_mat.roughness = 0.9
	var seat_xfs: Array[Transform3D] = []
	var seat_cols: Array[Color] = []
	var fan_xfs: Array[Transform3D] = []
	var fan_cols: Array[Color] = []
	var head_cols: Array[Color] = []
	var fan_custom: Array[Color] = []
	for s in sections:
		var base := Transform3D(Basis(Vector3.UP, s.rot), s.pos)
		var w: float = s.width
		var rows: int = s.rows
		# Concrete steps: one box per row.
		for r in rows:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w, ROW_RISE * (r + 1), ROW_DEPTH)
			mi.mesh = bm
			mi.material_override = step_mat
			mi.transform = base * Transform3D(Basis(), Vector3(0, ROW_RISE * (r + 1) * 0.5, r * ROW_DEPTH + ROW_DEPTH * 0.5))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		# Back wall behind the top row.
		var wall := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(w, 3.0, 0.3)
		wall.mesh = wb
		wall.material_override = step_mat
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.transform = base * Transform3D(Basis(), Vector3(0, ROW_RISE * rows + 1.5, rows * ROW_DEPTH + 0.15))
		add_child(wall)
		# Seats + fans.
		var n := int(w / SEAT_GAP)
		for r in rows:
			for i in n:
				var x := -w * 0.5 + SEAT_GAP * (i + 0.5)
				# Aisles every 14 seats.
				if i % 14 == 7:
					continue
				var local := Vector3(x, ROW_RISE * (r + 1), r * ROW_DEPTH + ROW_DEPTH * 0.55)
				var xf := base * Transform3D(Basis(), local)
				seat_xfs.append(xf)
				seat_cols.append(Color(0.13, 0.3, 0.62) if (r / 3) % 2 == 0 else Color(0.9, 0.45, 0.12))
				if randf() < FILL:
					var yaw := randf_range(-0.25, 0.25)
					var sc := randf_range(0.9, 1.08)
					var fxf := base * Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), local + Vector3(randf_range(-0.05, 0.05), 0.0, -0.05))
					fan_xfs.append(fxf)
					fan_cols.append(shirt_palette[randi() % shirt_palette.size()])
					head_cols.append(skins[randi() % skins.size()])
					fan_custom.append(Color(randf(), randf_range(0.6, 1.0), 0, 0))
	_add_multimesh(_seat_mesh(), seat_xfs, seat_cols, [], false)
	_add_multimesh(_fan_body_mesh(), fan_xfs, fan_cols, fan_custom, true)
	_add_multimesh(_fan_head_mesh(), fan_xfs, head_cols, fan_custom, true)
	_build_ad_boards()
	_build_courtside()
	_build_roof()
	_build_scoreboard()

func _add_multimesh(mesh: Mesh, xfs: Array[Transform3D], cols: Array[Color], custom: Array[Color], fan: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = fan
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
		if fan:
			mm.set_instance_custom_data(i, custom[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if fan:
		var sh := Shader.new()
		sh.code = FAN_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		_fan_mats.append(m)
		mmi.material_override = m
	else:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.6
		mmi.material_override = m
	add_child(mmi)

# --- low-poly meshes (local space: origin on the seat, fan faces -Z) ------------------

func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var p := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
	]
	var faces := [[0, 3, 2, 1, Vector3.FORWARD], [5, 6, 7, 4, Vector3.BACK], [4, 7, 3, 0, Vector3.LEFT],
		[1, 2, 6, 5, Vector3.RIGHT], [3, 7, 6, 2, Vector3.UP], [4, 0, 1, 5, Vector3.DOWN]]
	for f in faces:
		st.set_normal(f[4])
		for idx in [f[0], f[1], f[2], f[0], f[2], f[3]]:
			st.add_vertex(p[idx])

func _seat_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.22, -0.05), Vector3(0.46, 0.06, 0.4))
	_box(st, Vector3(0, 0.45, 0.17), Vector3(0.46, 0.46, 0.05))
	return st.commit()

func _fan_body_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.3, -0.12), Vector3(0.36, 0.14, 0.42))   # thighs
	_box(st, Vector3(0, 0.62, 0.0), Vector3(0.38, 0.52, 0.22))   # torso
	_box(st, Vector3(-0.23, 0.62, -0.04), Vector3(0.09, 0.44, 0.1))  # arms down
	_box(st, Vector3(0.23, 0.62, -0.04), Vector3(0.09, 0.44, 0.1))
	_box(st, Vector3(-0.08, 0.12, -0.3), Vector3(0.13, 0.26, 0.13))  # shins
	_box(st, Vector3(0.08, 0.12, -0.3), Vector3(0.13, 0.26, 0.13))
	return st.commit()

func _fan_head_mesh() -> Mesh:
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.26
	sm.radial_segments = 8
	sm.rings = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_normal(norms[i])
		st.add_vertex(verts[i] + Vector3(0, 1.0, 0.0))
	return st.commit()

# --- arena dressing -------------------------------------------------------------------

func _emissive(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _build_ad_boards() -> void:
	var board := _emissive(Color(0.07, 0.09, 0.16), 0.3)
	var texts := ["COURT KINGS", "GREEN = MONEY", "COURT KINGS", "HEAT CHECK"]
	var spots := [[Vector3(0, 0.45, 9.9), 0.0, 28.0], [Vector3(0, 0.45, -9.9), PI, 28.0],
		[Vector3(16.4, 0.45, 0), PI / 2, 16.0], [Vector3(-16.4, 0.45, 0), -PI / 2, 16.0]]
	for i in spots.size():
		var sp = spots[i]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sp[2], 0.9, 0.12)
		mi.mesh = bm
		mi.material_override = board
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = sp[0]
		mi.rotation.y = sp[1]
		add_child(mi)
		var reps := int(sp[2] / 9.0)
		for k in reps:
			var l := Label3D.new()
			l.text = texts[(i + k) % texts.size()]
			l.font = _font
			l.font_size = 64
			l.pixel_size = 0.008
			l.modulate = Color(1.0, 0.55, 0.15) if k % 2 == 0 else Color(0.45, 0.7, 1.0)
			l.outline_size = 0
			l.shaded = false
			l.position = Vector3(-sp[2] * 0.5 + (k + 0.5) * sp[2] / reps, 0, -0.07)
			l.rotation.y = PI
			mi.add_child(l)

func _build_courtside() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.1)
	var chair := StandardMaterial3D.new()
	chair.albedo_color = Color(0.13, 0.3, 0.62)
	# Scorer's table on the far sideline, with an LED front.
	var table := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(5.0, 0.8, 0.7)
	table.mesh = tb
	table.material_override = dark
	table.position = Vector3(0, 0.4, -9.35)
	add_child(table)
	var led := MeshInstance3D.new()
	var lq := QuadMesh.new()
	lq.size = Vector2(4.9, 0.55)
	led.mesh = lq
	led.material_override = _emissive(Color(1.0, 0.5, 0.12), 0.9)
	led.position = Vector3(0, 0.42, -8.99)
	add_child(led)
	var lt := Label3D.new()
	lt.text = "COURT KINGS"
	lt.font = _font
	lt.font_size = 72
	lt.pixel_size = 0.006
	lt.modulate = Color(0.05, 0.07, 0.14)
	lt.shaded = false
	lt.position = Vector3(0, 0.42, -8.98)
	add_child(lt)
	# Team benches either side of the table.
	for side in [-1.0, 1.0]:
		for k in 7:
			var c := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.5, 0.9, 0.5)
			c.mesh = cb
			c.material_override = chair
			c.position = Vector3(side * (4.5 + k * 0.65), 0.45, -9.45)
			add_child(c)

func _build_roof() -> void:
	var truss := StandardMaterial3D.new()
	truss.albedo_color = Color(0.1, 0.1, 0.12)
	var lamp := _emissive(Color(1.0, 0.97, 0.9), 3.0)
	for z in [-6.0, 0.0, 6.0]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(36, 0.35, 0.35)
		bar.mesh = bb
		bar.material_override = truss
		bar.position = Vector3(0, 14.0, z)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bar)
		for x in range(-15, 16, 5):
			var l := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(0.9, 0.15, 0.9)
			l.mesh = lb
			l.material_override = lamp
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.position = Vector3(x, 13.75, z)
			add_child(l)

func _build_scoreboard() -> void:
	var root := Node3D.new()
	root.position = Vector3(0, 10.5, 0)
	add_child(root)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.2, 2.4, 4.2)
	body.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.04, 0.05, 0.08)
	body.material_override = dark
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	var rim_mat := _emissive(Color(1.0, 0.5, 0.12), 1.2)
	for y in [-1.25, 1.25]:
		var ring := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(4.4, 0.12, 4.4)
		ring.mesh = rb
		ring.material_override = rim_mat
		ring.position.y = y
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
	var plate := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(4.1, 0.04, 4.1)
	plate.mesh = pb
	plate.material_override = dark
	plate.position.y = -1.33
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plate)
	# Cables up to the roof.
	for cx in [-1.6, 1.6]:
		var cab := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = 2.4
		cab.mesh = cm
		cab.material_override = dark
		cab.position = Vector3(cx, 2.4, 0)
		cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cab)
	for i in 4:
		var face := Node3D.new()
		face.rotation.y = i * PI / 2
		root.add_child(face)
		var title := _board_label("COURT KINGS", 56, Color(1.0, 0.55, 0.15))
		title.position = Vector3(0, 0.75, 2.12)
		face.add_child(title)
		var info := _board_label("PTS 0", 120, Color.WHITE)
		info.position = Vector3(0, -0.15, 2.12)
		face.add_child(info)
		_board_info.append(info)

func _board_label(t: String, size: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = _font
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = c
	l.shaded = false
	l.outline_size = 0
	return l

func set_match(you: int, cpu: int) -> void:
	for l in _board_info:
		l.text = "YOU %d  -  %d CPU" % [you, cpu]

func set_score(points: int, makes: int, shots: int) -> void:
	for l in _board_info:
		l.text = "PTS %d   %d/%d" % [points, makes, shots]

## Crowd reaction: 0.4 for a make, 1.0 for a green three or a dunk.
func cheer(strength: float) -> void:
	_excite = maxf(_excite, clampf(strength, 0.0, 1.0))

func _process(delta: float) -> void:
	if _excite > 0.0:
		_excite = maxf(_excite - delta * 0.35, 0.0)
	for m in _fan_mats:
		m.set_shader_parameter("excite", _excite)
