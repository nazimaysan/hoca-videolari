extends SceneTree
# Bir kerelik arac: iki iskelet icin BoneMap kaynaklarini uretir.
# Calistirma: godot --headless -s res://retarget/olustur_bonemap.gd

func _init() -> void:
	var ue := {
		"Root": "root", "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02",
		"UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head",
	}
	var rig := {
		"Root": "root", "Hips": "DEF-hips", "Spine": "DEF-spine.001", "Chest": "DEF-spine.002",
		"UpperChest": "DEF-spine.003", "Neck": "DEF-neck", "Head": "DEF-head",
	}
	for side in [["Left", "l", "L"], ["Right", "r", "R"]]:
		var s: String = side[0]
		var u: String = side[1]
		var r: String = side[2]
		ue[s + "Shoulder"] = "clavicle_" + u
		ue[s + "UpperArm"] = "upperarm_" + u
		ue[s + "LowerArm"] = "lowerarm_" + u
		ue[s + "Hand"] = "hand_" + u
		ue[s + "UpperLeg"] = "thigh_" + u
		ue[s + "LowerLeg"] = "calf_" + u
		ue[s + "Foot"] = "foot_" + u
		ue[s + "Toes"] = "ball_" + u
		rig[s + "Shoulder"] = "DEF-shoulder." + r
		rig[s + "UpperArm"] = "DEF-upper_arm." + r
		rig[s + "LowerArm"] = "DEF-forearm." + r
		rig[s + "Hand"] = "DEF-hand." + r
		rig[s + "UpperLeg"] = "DEF-thigh." + r
		rig[s + "LowerLeg"] = "DEF-shin." + r
		rig[s + "Foot"] = "DEF-foot." + r
		rig[s + "Toes"] = "DEF-toe." + r
		var parts := ["Metacarpal", "Proximal", "Distal"]
		for i in 3:
			ue[s + "Thumb" + parts[i]] = "thumb_0%d_%s" % [i + 1, u]
			rig[s + "Thumb" + parts[i]] = "DEF-thumb.0%d.%s" % [i + 1, r]
		var segs := ["Proximal", "Intermediate", "Distal"]
		var fingers := {"Index": ["index", "index"], "Middle": ["middle", "middle"], "Ring": ["ring", "ring"], "Little": ["pinky", "pinky"]}
		for f in fingers:
			for i in 3:
				ue[s + f + segs[i]] = "%s_0%d_%s" % [fingers[f][0], i + 1, u]
				rig[s + f + segs[i]] = "DEF-f_%s.0%d.%s" % [fingers[f][1], i + 1, r]
	_kaydet(ue, "res://retarget/bonemap_karakter.tres")
	_kaydet(rig, "res://retarget/bonemap_animasyon.tres")
	quit()

func _kaydet(map: Dictionary, path: String) -> void:
	var bm := BoneMap.new()
	bm.profile = SkeletonProfileHumanoid.new()
	for k in map:
		bm.set_skeleton_bone_name(StringName(k), StringName(map[k]))
	var err := ResourceSaver.save(bm, path)
	print(path, " -> ", err)
