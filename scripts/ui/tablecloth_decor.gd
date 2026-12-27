extends "res://scripts/ui/table_piece.gd"


func _mount() -> void:
	super._mount()
	# runner 的四种布料仅底色不同，共用原几何、顶点色和粗糙度。
	var cloth := _model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var weave := ShaderMaterial.new()
	weave.shader = preload("res://shaders/runner.gdshader")
	for index in cloth.mesh.get_surface_count():
		var fabric := cloth.mesh.surface_get_material(index) as StandardMaterial3D
		weave.set_shader_parameter(fabric.resource_name.to_lower(), fabric.albedo_color)
		weave.set_shader_parameter("roughness", fabric.roughness)
	cloth.material_override = weave
