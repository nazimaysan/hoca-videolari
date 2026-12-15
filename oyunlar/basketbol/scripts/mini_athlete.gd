class_name MiniAthlete
extends Node3D
## Mini mode player: Kenney cartoon character with the same interface as Athlete.
## Jersey, shorts, skin and hair colours are applied by a shader over the skin texture.

const MODELS := {
	"medium": "res://assets/mini/character-medium.glb",
	"large": "res://assets/mini/character-large.glb",
	"small": "res://assets/mini/character-small.glb",
	"feminine": "res://assets/mini/character-feminine.glb",
}
const ANIMS := {"Idle": "idle", "Jog_Fwd": "run", "Sprint": "run", "Jump": "jump", "Jump_Start": "jump",
	"Jump_Land": "idle", "Walk": "walk", "Shoot": "shoot", "Crouch": "crouch", "Hit": "crouch", "Punch_Jab": "shoot", "Dance": "idle", "Crouch_Fwd": "crouch", "Crouch_Idle": "crouch"}
const SCALE := 0.36

static var _lib: AnimationLibrary

var skeleton: Skeleton3D
var anim: AnimationPlayer
var shot_pose: ShotPose
var _root: Node3D
var _current := ""

func build(look: Dictionary) -> void:
	var kind: String = look.get("mini_body", "feminine" if not look.get("male", true) else "medium")
	_root = (load(MODELS[kind]) as PackedScene).instantiate()
	_root.scale = Vector3.ONE * SCALE * look.get("height", 1.0)
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/mini_body.gdshader")
	mat.set_shader_parameter("skin_tex", load(look.get("mini_skin", "res://assets/mini/skin_base.png")))
	mat.set_shader_parameter("jersey", look.get("jersey", Color(0.12, 0.31, 0.62)))
	mat.set_shader_parameter("trim", look.get("trim", Color.WHITE))
	mat.set_shader_parameter("shorts", look.get("shorts", Color(0.12, 0.31, 0.62)))
	mat.set_shader_parameter("shoes", look.get("shoes", Color(1.0, 0.48, 0.1)))
	mat.set_shader_parameter("skin", look.get("mini_skin_tone", Color(0.96, 0.62, 0.48)))
	mat.set_shader_parameter("hair", look.get("hair_color", Color(0.15, 0.08, 0.05)))
	for m in _root.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat
	_setup_animation()
	shot_pose = ShotPose.new()
	shot_pose.bone_map = {"RightUpperArm": "RightArm", "RightLowerArm": "RightForeArm",
		"LeftUpperArm": "LeftArm", "LeftLowerArm": "LeftForeArm"}
	shot_pose.influence = 0.0
	skeleton.add_child(shot_pose)

func _setup_animation() -> void:
	if _lib == null:
		_lib = AnimationLibrary.new()
		for f in ["idle", "run", "jump", "walk", "shoot", "crouch"]:
			var src: Node = (load("res://assets/mini/anim/%s.glb" % f) as PackedScene).instantiate()
			var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
			for n in ap.get_animation_list():
				if n.begins_with("0_"):
					continue
				var a: Animation = ap.get_animation(n).duplicate(true)
				a.loop_mode = Animation.LOOP_NONE if f in ["jump", "shoot"] else Animation.LOOP_LINEAR
				_lib.add_animation(f, a)
				break
			src.free()
	anim = AnimationPlayer.new()
	_root.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", _lib)
	anim.play("idle")

func play(n: String, blend := 0.2, speed := 1.0) -> void:
	var k: String = ANIMS.get(n, "idle")
	if anim == null or not anim.has_animation(k):
		return
	if _current == k and anim.is_playing():
		anim.speed_scale = speed
		return
	_current = k
	anim.play(k, blend)
	anim.speed_scale = speed

func bone_world(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin
