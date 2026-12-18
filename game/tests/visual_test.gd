extends SceneTree
const District=preload("res://scripts/scene.gd")
const Harbor=preload("res://scripts/harbor.gd")
const RoundSim=preload("res://scripts/round.gd")

func _initialize():
	var land=Harbor.new()
	var district=District.new()
	root.add_child(district)
	district.setup(land)
	var s=RoundSim.new(land)
	s.start([0,1])
	district.at_menu(s,1,0.1)
	print("DISTRICT READY ",district.get_child_count())
	if DisplayServer.get_name()!="headless":
		for j in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		print("CAPTURE ",root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../tmp/court.png")))
		district.reset_view(s,1)
		for j in 15:
			district.render(s,1,1,0.04)
			await process_frame
		await RenderingServer.frame_post_draw
		print("CAPTURE ",root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../tmp/avatar.png")))
	quit()
