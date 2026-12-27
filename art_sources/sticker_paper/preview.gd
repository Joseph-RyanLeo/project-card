extends SceneTree

## 独立纸面预览，只用正式组件，输出透明4倍纹理及舞台截图。
const Paper := preload("res://scripts/ui/sticker_paper.gd")


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	root.size = Vector2i(1040, 790)
	var background := ColorRect.new()
	background.size = Vector2(1040, 790)
	background.color = Color("302a25")
	root.add_child(background)
	var paper := Paper.new()
	paper.position = Vector2(128, 90)
	paper.scale = Vector2.ONE * 4.0
	root.add_child(paper)
	for i in 5:
		await process_frame
		await RenderingServer.frame_post_draw
	var folder := "res://art_sources/sticker_paper/"
	var image: Image = paper.get_node("PaperAndShadow").texture.get_image()
	var status := image.save_png(folder.path_join("paper.png"))
	print("PAPER_CAPTURE ", image.get_size(), " result=", status, " native=", paper.size)
	root.get_texture().get_image().save_png(folder.path_join("preview.png"))
	# 后建第二张应直接用静态缓存，不再保留3D视口。
	var cached := Paper.new()
	cached.position = Vector2(20, 20)
	root.add_child(cached)
	await process_frame
	print("PAPER_CACHE children=", cached.get_child_count(), " viewport=", cached.get_node_or_null("PaperBake"))
	quit(0 if status == OK else 1)
