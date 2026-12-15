class_name ShotPose
extends SkeletonModifier3D
## Procedural jump-shot arms, blended over the animation with `influence`.
## phase 0 = set point (ball above forehead), 1 = release / follow-through.
## Skeleton space: +Y up, +Z forward, character's right is -X.

var phase := 0.0
## Rename humanoid bones for rigs with other names (Mini mode).
var bone_map := {}
## "shot" (default), "reach" (steal), "block", "dribble" or a celebration ("flex", "too_small", "goggles", "calm").
var pose := "shot"
## World position of the ball, used by the dribble pose.
var ball_world := Vector3.ZERO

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
	if pose == "dribble":
		_dribble(sk)
		return
	if pose == "flex":
		for side in [["Right", -1.0], ["Left", 1.0]]:
			_aim(sk, side[0] + "UpperArm", Vector3(side[1], 0.15, 0.1))
			_aim(sk, side[0] + "LowerArm", Vector3(side[1] * 0.15, 1.0, 0.05))
			_aim(sk, side[0] + "Hand", Vector3(-side[1] * 0.5, 0.8, 0.0))
		return
	if pose == "too_small":
		# Hand flat, low and out: "too small".
		_aim(sk, "RightUpperArm", Vector3(-0.55, -0.6, 0.55))
		_aim(sk, "RightLowerArm", Vector3(-0.2, -0.35, 1.0))
		_aim(sk, "RightHand", Vector3(-0.1, 0.0, 1.0))
		_aim(sk, "LeftUpperArm", Vector3(0.6, -0.75, 0.1))
		return
	if pose == "goggles":
		# Three-goggles around the eyes.
		for side in [["Right", -1.0], ["Left", 1.0]]:
			_aim(sk, side[0] + "UpperArm", Vector3(side[1] * 0.85, 0.1, 0.5))
			_aim(sk, side[0] + "LowerArm", Vector3(-side[1] * 0.75, 0.55, 0.2))
			_aim(sk, side[0] + "Hand", Vector3(-side[1] * 0.2, 1.0, 0.1))
		return
	if pose == "calm":
		# Palms down, patting: "calm down".
		var bob := sin(phase * TAU * 3.0) * 0.25
		for side in [["Right", -1.0], ["Left", 1.0]]:
			_aim(sk, side[0] + "UpperArm", Vector3(side[1] * 0.45, -0.55, 0.65))
			_aim(sk, side[0] + "LowerArm", Vector3(side[1] * 0.1, -0.1 + bob, 1.0))
			_aim(sk, side[0] + "Hand", Vector3(0.0, -0.3 + bob, 1.0))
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

## Dribble: the arm on the ball's side reaches for the ball (elbow out, never lower than
## the hip), the other arm makes a forearm bar in front.
func _dribble(sk: Skeleton3D) -> void:
	var b := sk.global_transform.affine_inverse() * ball_world
	var right := b.x < 0.0
	var on := "Right" if right else "Left"
	var off := "Left" if right else "Right"
	var sx := -1.0 if right else 1.0
	var ua := sk.find_bone(bone_map.get(on + "UpperArm", on + "UpperArm"))
	var hb := sk.find_bone(bone_map.get(on + "Hand", on + "Hand"))
	if ua < 0 or hb < 0:
		return
	var sh := sk.get_bone_global_pose(ua).origin
	var arm_len := sk.get_bone_global_rest(ua).origin.distance_to(sk.get_bone_global_rest(hb).origin)
	var tgt := b
	tgt.y = maxf(tgt.y, sh.y - arm_len * 0.92)
	var d := (tgt - sh).normalized()
	_aim(sk, on + "UpperArm", (d + Vector3(sx * 0.35, -0.15, -0.1)).normalized())
	_aim(sk, on + "LowerArm", d)
	_aim(sk, on + "Hand", (d + Vector3(0, -0.6, 0.2)).normalized())
	_aim(sk, off + "UpperArm", Vector3(-sx * 0.45, -0.55, 0.55))
	_aim(sk, off + "LowerArm", Vector3(sx * 0.35, 0.05, 1.0))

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
