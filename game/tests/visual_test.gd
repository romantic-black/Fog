extends SceneTree
const District=preload("res://scripts/scene.gd")
const Harbor=preload("res://scripts/harbor.gd")
const Sim=preload("res://scripts/round.gd")
var land=Harbor.new()
var scene=District.new()
var s=Sim.new(land)

func _initialize():
	call_deferred("_render")

func _still(id:String,slot:int):
	if slot>=0:
		scene.reset_view(s,slot)
	for n in 14:
		if slot>=0:
			scene.render(s,slot,4.5+0.016*n,0.035)
		else:
			scene.at_menu(s,0.42+n*0.016,0.04)
		await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		print(id," ",root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../tmp/b2-"+id+".png")))

func _render():
	root.add_child(scene)
	s.start([1,2])
	scene.setup(land)
	await _still("home",-1)
	await _still("start",1)
	var p=s.players[1]
	var g=s.players[0]
	p.pos=Vector2(-10,2.05)
	p.yaw=PI
	await _still("door",1)
	p.pos=Vector2(-10,6.5)
	p.yaw=0
	g.pos=Vector2(-10,1.14)
	g.yaw=PI
	p.move=Vector2.RIGHT
	s.advance(0.02)
	scene.echo_wave(p.pos,"wood",0.71)
	await _still("echo",0)
	p.move=Vector2.ZERO
	for i in 20:
		s.advance(1.0/60)
	await _still("silent",0)
	g.pos=Vector2(0,6)
	g.yaw=PI
	p.pos=Vector2(0,10)
	await _still("mist",1)
	p.pos=Vector2(-12,-15.8)
	await _still("part",1)
	p.pos=Harbor.DUCTS[0][0]
	s.use(p,"duct",0)
	await _still("crawl",1)
	print("VISUAL_TEST OK")
	quit()
