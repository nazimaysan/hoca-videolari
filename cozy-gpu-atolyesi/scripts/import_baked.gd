@tool
extends EditorScenePostImport
## İçe aktarılan modellere doğru malzemeyi takar (dosya adına göre).

func _post_import(scene: Node) -> Object:
	var id := get_source_file().get_file().get_basename()
	var material := _material_for(id)
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			mesh.mesh.surface_set_material(i, material)
		if id != "gpu":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return scene


func _material_for(id: String) -> Material:
	if id == "gpu":
		var m := ORMMaterial3D.new()
		m.albedo_texture = load("res://textures/gpu_albedo.png")
		m.orm_texture = load("res://textures/gpu_orm.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return m
	var s := ShaderMaterial.new()
	if id == "glass":
		s.shader = load("res://shaders/rain_glass.gdshader")
		s.set_shader_parameter("sky", load("res://textures/sky.png"))
	else:
		s.shader = load("res://shaders/baked.gdshader")
		s.set_shader_parameter("lit", load("res://textures/%s.png" % id))
	return s
