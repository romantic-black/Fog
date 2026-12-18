extends SceneTree

const Game=preload("res://scripts/main.gd")
var app
var failures=0
var graphics=false
var capture_path=""

func _initialize():
	call_deferred("_run")

func _check(ok:bool,id:String):
	if not ok:
		failures+=1
		printerr("FLOW FAILED ",id)

func _key(code:Key):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=true
	app._input(event)
	event.pressed=false
	app._input(event)

func shot(id:String):
	for i in (7 if graphics else 2):
		await process_frame
	if graphics:
		await RenderingServer.frame_post_draw
		var err=root.get_texture().get_image().save_png(capture_path+id+".png")
		_check(err==OK,"save "+id)
	print("FLOW ",id)

func _run():
	graphics=DisplayServer.get_name()!="headless"
	capture_path=ProjectSettings.globalize_path("res://../tmp/inside-")
	app=Game.new()
	app.automated=true
	root.add_child(app)
	await shot("title")
	_check(app.ui.buttons.size()==4,"main menu")
	_key(KEY_ENTER)
	await shot("solo")
	_key(KEY_ENTER)
	await shot("play")
	_check(app.session.active and app.session.slot==1,"solo")
	var s=app.sim
	var p=s.players[1]
	_key(KEY_E)
	_check(p.glass==1,"spawn pickup")
	_key(KEY_Q)
	_check(s.shots.size()==1,"throw")
	_key(KEY_F)
	_check(not p.lit,"lighter")
	var walk=InputEventKey.new()
	walk.keycode=KEY_W
	walk.physical_keycode=KEY_W
	walk.pressed=true
	Input.parse_input_event(walk)
	var prev:Vector2=p.pos
	for j in 15:
		await physics_frame
	walk.pressed=false
	Input.parse_input_event(walk)
	_check(p.pos.y<prev.y-0.33,"W moves forward")
	_key(KEY_ESCAPE)
	var t=s.time
	await shot("pause")
	_check(s.time==t,"paused")
	app.choose("manual")
	await shot("help")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_check(app.ui.page=="play","resume")
	Input.action_press("ui_focus_next")
	var tab=InputEventKey.new()
	tab.keycode=KEY_TAB
	tab.physical_keycode=KEY_TAB
	tab.pressed=true
	Input.parse_input_event(tab)
	await shot("map")
	tab.pressed=false
	Input.parse_input_event(tab)
	Input.action_release("ui_focus_next")
	app.choose("safe")
	_check(s.practice,"walkthrough")
	p=s.players[1]
	p.pos=Vector2(-10,2.9)
	app.world.local_pos=p.pos
	app.world.face_yaw=PI
	_key(KEY_E)
	_check(s.opened[4],"open")
	for j in 13:
		await physics_frame
	p.pos=Vector2(-10,7.9)
	app.world.local_pos=p.pos
	app.world.face_yaw=2.87
	await shot("market")
	p.pos=Vector2(-12,15.95)
	app.world.local_pos=p.pos
	app.world.face_pitch=-0.39
	app.world.face_yaw=PI
	await shot("fuse")
	_key(KEY_E)
	_check(p.fuse,"fuse")
	for j in 3:
		if j>0:
			p.pos=s.items[(j-1)*3].approach
			app.world.face_yaw=0
			_key(KEY_E)
		p.pos=Vector2(0,3.13)
		app.world.face_yaw=0
		_key(KEY_E)
		_check(s.installed==j+1,"installed")
	app.world.local_pos=p.pos
	app.world.face_pitch=0.1
	await shot("power")
	p.pos=s.land.EXIT
	_key(KEY_E)
	await physics_frame
	await physics_frame
	await shot("report")
	_check(app.ui.page=="end","results")
	app.choose("again")
	_check(s.practice and s.installed==0 and s.result=="","replay")
	app.choose("home")
	app.choose("ghost")
	s.players[0].pos=Vector2(0,-13.45)
	s.players[1].pos=Vector2(0.85,-9.6)
	s.players[1].yaw=0
	s.players[1].owner=21
	s.players[1].move=Vector2.RIGHT
	app.world.local_pos=s.players[0].pos
	app.world.face_yaw=PI
	app.ui.expires=0
	await physics_frame
	await physics_frame
	await shot("hunt")
	_check(app.session.slot==0,"ghost")
	_check(not app.world.real.visible and app.world.acoustic.visible,"separate vision")
	_check(not app.world.actors[1].base.visible and app.world.imprints[1].base.visible,"echo only")
	s.players[1].move=Vector2.ZERO
	for i in 12:
		await physics_frame
	await shot("quiet")
	_check(not app.world.imprints[1].base.visible,"silent player vanishes")
	s.players[0].pos=s.land.DUCTS[3][0]
	_key(KEY_E)
	await shot("ceiling")
	_check(s.players[0].vent==3 and app.world.pipe.visible,"overhead shortcut")
	app.choose("home")
	app.choose("lan")
	await shot("lan")
	app.choose("host")
	_check(app.ui.page=="lobby","host lobby")
	app.choose("role")
	_check(app.session.hunter==1,"request ghost")
	app.choose("start")
	_check(app.ui.page=="play" and app.session.slot==0,"host ghost")
	app.choose("home")
	app.sound.stop_all()
	await create_timer(0.28).timeout
	print("FLOW_TEST failures=",failures)
	quit(0 if failures==0 else 1)
