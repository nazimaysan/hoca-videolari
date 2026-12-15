class_name Athlete
extends Node3D
## Visual player: realistic base body + hair + jersey/shorts/shoes painted by a shader,
## driven by the retargeted Universal Animation Library.

const BODY := {
	true: "res://assets/characters/Superhero_Male_FullBody.gltf",
	false: "res://assets/characters/Superhero_Female_FullBody.gltf",
}
const SKIN_TEX := {
	"male_dark": "res://assets/characters/T_Superhero_Male_Dark.png",
	"male_light": "res://assets/characters/T_Superhero_Male_Light.png",
	"female_dark": "res://assets/characters/T_Superhero_Female_Dark_BaseColor.png",
	"female_light": "res://assets/characters/T_Superhero_Female_Light_BaseColor.png",
}
const HAIR := ["Hair_Buzzed", "Hair_SimpleParted", "Hair_Long", "Hair_Buns", "Hair_BuzzedFemale", ""]

static var _anim_lib: AnimationLibrary
static var _shader: Shader
static var _cloth_shader: Shader

var skeleton: Skeleton3D
var anim: AnimationPlayer
var shot_pose: ShotPose
var _body_root: Node3D
var _current := ""

## look: {male, dark_skin, skin_tint, hair, beard, jersey, shorts, shoes, socks}
func build(look: Dictionary) -> void:
	var male: bool = look.get("male", true)
	_body_root = (load(BODY[male]) as PackedScene).instantiate()
	add_child(_body_root)
	skeleton = _body_root.get_node("%GeneralSkeleton")
	_dress(look, male)
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = look.get("hair_color", Color(0.06, 0.045, 0.035))
	hair_mat.roughness = 0.75
	for eb in skeleton.get_children():
		if eb is MeshInstance3D and String(eb.name).to_lower().begins_with("eyebrow"):
			(eb as MeshInstance3D).material_override = hair_mat
	_attach_hair(look.get("hair", "Hair_Buzzed"), hair_mat)
	if male and look.get("beard", false):
		_attach_hair("Hair_Beard", hair_mat)
	_setup_animation()
	shot_pose = ShotPose.new()
	shot_pose.influence = 0.0
	skeleton.add_child(shot_pose)

func _dress(look: Dictionary, male: bool) -> void:
	if _shader == null:
		_shader = load("res://scripts/athlete_body.gdshader")
	var key := ("male_" if male else "female_") + ("dark" if look.get("dark_skin", false) else "light")
	var g := "Male" if male else "Female"
	for mi in skeleton.get_children():
		if not (mi is MeshInstance3D) or not String(mi.name).to_lower().begins_with("superhero"):
			continue
		var mesh_in: Mesh = mi.mesh
		var mesh_out := ArrayMesh.new()
		for s in mesh_in.get_surface_count():
			var arrays := mesh_in.surface_get_arrays(s)
			arrays[Mesh.ARRAY_COLOR] = _cloth_masks(arrays[Mesh.ARRAY_VERTEX], male)
			var fmt: int = mesh_in.surface_get_format(s) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES & ~Mesh.ARRAY_FLAG_USES_EMPTY_VERTEX_ARRAY
			mesh_out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt | Mesh.ARRAY_FORMAT_COLOR)
		mi.mesh = mesh_out
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("albedo_tex", load(SKIN_TEX[key]))
		m.set_shader_parameter("normal_tex", load("res://assets/characters/T_Superhero_%s_Normal.png" % g))
		m.set_shader_parameter("rough_tex", load("res://assets/characters/T_Superhero_%s_Roughness.png" % g))
		m.set_shader_parameter("skin_tint", look.get("skin_tint", Color.WHITE))
		m.set_shader_parameter("jersey_col", look.get("jersey", Color(0.12, 0.31, 0.62)))
		m.set_shader_parameter("trim_col", look.get("trim", Color(1.0, 0.48, 0.1)))
		m.set_shader_parameter("shorts_col", look.get("shorts", Color(0.12, 0.31, 0.62)))
		m.set_shader_parameter("shoe_col", look.get("shoes", Color(0.95, 0.95, 0.95)))
		m.set_shader_parameter("sock_col", look.get("socks", Color(0.95, 0.95, 0.95)))
		mi.material_override = m
		_add_shells(mi, mesh_out, look, male)

## Loose jersey and shorts: copies of the body's torso / hip triangles pushed out along the
## normals, skinned to the same skeleton, with trim on the armholes, neck and hems.
func _add_shells(body: MeshInstance3D, mesh: ArrayMesh, look: Dictionary, male: bool) -> void:
	if _cloth_shader == null:
		_cloth_shader = load("res://scripts/cloth.gdshader")
	var chest_w := 0.175 if male else 0.16
	for part in ["jersey", "shorts"]:
		var out := ArrayMesh.new()
		for si in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var keep := PackedByteArray()
			keep.resize(verts.size())
			for i in verts.size():
				var v := verts[i]
				var ax := absf(v.x)
				var k := false
				if part == "jersey":
					if v.y > 0.92 and v.y < 1.47:
						var in_torso := ax < chest_w or (ax < chest_w + 0.045 and v.y < 1.33)
						var neckline := v.y > 1.4 and ax < 0.075 and v.z > -0.02
						k = in_torso and not neckline
				else:
					k = v.y > 0.5 and v.y < 1.06 and ax < 0.3
				keep[i] = 1 if k else 0
			var new_idx := PackedInt32Array()
			var edge_count := {}
			for t in range(0, idx.size(), 3):
				var a := idx[t]
				var b := idx[t + 1]
				var c := idx[t + 2]
				if keep[a] and keep[b] and keep[c]:
					new_idx.append_array([a, b, c])
					for e in [[a, b], [b, c], [c, a]]:
						var key := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
						edge_count[key] = edge_count.get(key, 0) + 1
			if new_idx.is_empty():
				continue
			var cols := PackedColorArray()
			cols.resize(verts.size())
			cols.fill(Color(0, 0, 0, 0))
			for key in edge_count:
				if edge_count[key] == 1:
					for vi in [key.x, key.y]:
						var y: float = verts[vi].y
						var trim_here: bool = (part == "jersey" and y > 1.2) or (part == "shorts" and y < 0.7)
						if trim_here:
							cols[vi] = Color(1, 0, 0, 0)
			var moved := PackedVector3Array()
			moved.resize(verts.size())
			for i in verts.size():
				var v := verts[i]
				var off := 0.016
				if part == "jersey":
					off += maxf(1.15 - v.y, 0.0) * 0.09
				else:
					off = 0.02 + maxf(0.78 - v.y, 0.0) * 0.16
				moved[i] = v + norms[i] * off
			arrays[Mesh.ARRAY_VERTEX] = moved
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_INDEX] = new_idx
			arrays[Mesh.ARRAY_TANGENT] = null
			var fmt: int = mesh.surface_get_format(si) & ~Mesh.ARRAY_FORMAT_TANGENT & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt | Mesh.ARRAY_FORMAT_COLOR)
		if out.get_surface_count() == 0:
			continue
		var shell := MeshInstance3D.new()
		shell.name = "Cloth_" + part
		shell.mesh = out
		body.get_parent().add_child(shell)
		shell.transform = body.transform
		shell.skin = body.skin
		shell.skeleton = shell.get_path_to(skeleton)
		var m := ShaderMaterial.new()
		m.shader = _cloth_shader
		m.set_shader_parameter("cloth_col", look.get(part, Color(0.12, 0.31, 0.62)))
		m.set_shader_parameter("trim_col", look.get("trim", Color.WHITE))
		shell.material_override = m

## Per-vertex cloth masks from the T-pose: r = jersey, g = shorts, b = shoes, a = socks.
func _cloth_masks(verts: PackedVector3Array, male: bool) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(verts.size())
	var chest_w := 0.175 if male else 0.16
	for i in verts.size():
		var v: Vector3 = verts[i]
		var ax := absf(v.x)
		var c := Color(0, 0, 0, 0)
		if v.y < 0.13:
			c.b = 1.0
		elif v.y < 0.24:
			c.a = 1.0
		elif v.y > 0.52 and v.y < 1.0 and ax < 0.3:
			c.g = 1.0
		elif v.y >= 1.0 and v.y < 1.47:
			var in_torso := ax < chest_w or (ax < chest_w + 0.045 and v.y < 1.33)
			var neckline := v.y > 1.4 and ax < 0.075 and v.z > -0.02
			if in_torso and not neckline:
				c.r = 1.0
		out[i] = c
	return out

func _attach_hair(name_: String, mat: Material = null) -> void:
	if name_ == "":
		return
	var scene: PackedScene = load("res://assets/hair/%s.gltf" % name_)
	if scene == null:
		return
	var inst := scene.instantiate()
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		inst.free()
		return
	var head := skeleton.find_bone("Head")
	var att := BoneAttachment3D.new()
	att.bone_name = "Head"
	skeleton.add_child(att)
	# Hair was modelled around the T-pose body with origin at 0: undo the head rest transform.
	# Use the skin bind pose (mesh space -> head bone space); the rest fixer changes bone rests.
	var head_rest := skeleton.get_bone_global_rest(head)
	var bind_found := false
	var bind := Transform3D.IDENTITY
	for b in _body_root.find_children("*", "MeshInstance3D", true, false):
		var sk: Skin = (b as MeshInstance3D).skin
		if sk == null:
			continue
		for i in sk.get_bind_count():
			var bn := sk.get_bind_name(i)
			if bn == "Head" or (bn == "" and sk.get_bind_bone(i) == head):
				bind = sk.get_bind_pose(i)
				bind_found = true
				break
		if bind_found:
			break
	if not bind_found:
		bind = head_rest.affine_inverse()
	for m in meshes:
		var mi: MeshInstance3D = m
		var xf := mi.global_transform if mi.is_inside_tree() else _local_to(inst, mi)
		mi.get_parent().remove_child(mi)
		mi.owner = null
		att.add_child(mi)
		mi.transform = bind * xf
		if mat:
			mi.material_override = mat
	inst.free()

func _local_to(root: Node, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _setup_animation() -> void:
	if _anim_lib == null:
		var src: Node = (load("res://assets/anim/AnimationLibrary_Godot_Standard.gltf") as PackedScene).instantiate()
		var ap: AnimationPlayer = src.get_node("AnimationPlayer")
		_anim_lib = ap.get_animation_library("").duplicate(true)
		for n in ["Jump_Start", "Jump_Land", "Punch_Jab", "Interact"]:
			if _anim_lib.has_animation(n):
				_anim_lib.get_animation(n).loop_mode = Animation.LOOP_NONE
		src.free()
	anim = AnimationPlayer.new()
	_body_root.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", _anim_lib)
	anim.play("Idle")

func play(n: String, blend := 0.2, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if _current == n and anim.is_playing():
		anim.speed_scale = speed
		return
	_current = n
	anim.play(n, blend)
	anim.speed_scale = speed

func bone_world(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin
