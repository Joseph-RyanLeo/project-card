@tool
extends EditorScenePostImport


# 事件板摆件用 COLOR_0 存储涂装和遮蔽，导入后逐表面启用，避免首个材质显示为白色。
func _post_import(scene: Node) -> Object:
	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh
		for index in mesh.get_surface_count():
			var material := mesh.surface_get_material(index) as StandardMaterial3D
			if material and mesh.surface_get_format(index) & Mesh.ARRAY_FORMAT_COLOR:
				material.vertex_color_use_as_albedo = true
	return scene
