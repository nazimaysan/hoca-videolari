class_name ShotPose
extends SkeletonModifier3D
## Procedural jump-shot arms, blended over the animation with `influence`.
## phase 0 = set point (ball above forehead), 1 = release / follow-through.
## Skeleton space: +Y up, +Z forward, character's right is -X.

var phase := 0.0
## Rename humanoid bones for rigs with other names (Mini mode).
var bone_map := {}
## "shot" (default), "reach" (steal) or "block".
var pose := "shot"

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var p := clampf(phase, 0.0, 1.0)
	if pose == "reach":
		# Steal: lean in and stab the right hand down at the ball, left arm out for balance.
		_aim(sk, "RightUpperArm", Vector3(-0.15, -0.25, 1.0))
		_aim(sk, "RightLowerArm", Vector3(-0.05, -0.45, 1.0))
		_aim(sk, "RightHand", Vector3(0.0, -0.6, 1.0))
		_aim(sk, "LeftUpperArm", Vector3(0.8, -0.3, 0.4))
		return
	if pose == "block":
		# Block: both arms straight up, slightly forward.
		for side in [["Right", -0.12], ["Left", 0.12]]:
			_aim(sk, side[0] + "UpperArm", Vector3(side[1], 1.0, 0.18))
			_aim(sk, side[0] + "LowerArm", Vector3(side[1] * 0.5, 1.0, 0.22))
			_aim(sk, side[0] + "Hand", Vector3(0.0, 1.0, 0.1))
		return
	# Shooting (right) arm: elbow under the ball, then extend up and snap the wrist.
	_aim(sk, "RightUpperArm", Vector3(-0.25, 0.45, 0.85).lerp(Vector3(-0.12, 0.9, 0.42), p))
	_aim(sk, "RightLowerArm", Vector3(0.18, 0.95, -0.15).lerp(Vector3(-0.02, 0.85, 0.52), p))
	_aim(sk, "RightHand", Vector3(0.1, 0.3, -0.95).lerp(Vector3(0.0, -0.55, 0.85), p))
	# Guide (left) hand on the side of the ball, falls away on release.
	_aim(sk, "LeftUpperArm", Vector3(0.45, 0.35, 0.82).lerp(Vector3(0.55, 0.55, 0.62), p))
	_aim(sk, "LeftLowerArm", Vector3(-0.55, 0.8, 0.2).lerp(Vector3(-0.1, 0.9, 0.4), p))

func _aim(sk: Skeleton3D, bone: String, dir: Vector3) -> void:
	var b := sk.find_bone(bone_map.get(bone, bone))
	if b < 0:
		return
	var parent := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var g := sk.get_bone_global_pose(b)
	var cur := g.basis.y.normalized()
	var want := dir.normalized()
	if cur.dot(want) > 0.9999:
		return
	var q := Quaternion(cur, want)
	var new_basis := Basis(q) * g.basis
	var local := pg.basis.inverse() * new_basis
	sk.set_bone_pose_rotation(b, local.get_rotation_quaternion())
