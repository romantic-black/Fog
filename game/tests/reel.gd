extends SceneTree

# Reproducible in-engine capture, no microphone input or live peers.
const Game=preload("res://scripts/main.gd")
var app

func _initialize():
	call_deferred("_run")

func _run():
	app=Game.new()
	app.automated=true
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.session.solo(true,1)
	var s=app.sim
	var g=s.players[0]
	var p=s.players[1]
	p.owner=1
	p.pos=Vector2(-8.25,6.24)
	p.yaw=PI/2
	p.glass=1
	g.pos=Vector2(-10.27,0.26)
	g.yaw=PI
	g.keys=s.LISTEN
	app.world.reset_view(s,0)
	app.world.face_yaw=PI
	for frame in 420:
		match frame:
			0:
				app.ui.toast("隔着食堂的门    /    对方正在走动")
				p.move=Vector2.UP
			59:
				app.ui.toast("停步    /    人形消失")
				p.move=Vector2.ZERO
			100:
				app.ui.toast("按住 Ctrl 轻步    /    移动时保持安静")
				p.yaw=-PI/2
				p.move=Vector2.UP
				p.keys=s.SNEAK
			169:
				p.move=Vector2.ZERO
				app.ui.toast("敲响    /    原地也会显形")
				s.act(1,s.KNOCK)
			215:
				app.ui.toast("投出空瓶    /    碎裂声只有波纹")
				s.act(1,s.THROW)
			275:
				app.session.solo(false,1)
				g=s.players[0]
				p=s.players[1]
				p.pos=Vector2(0.66,-7.68)
				p.yaw=0.1
				g.owner=1
				g.pos=Vector2(0,-13.36)
				g.yaw=PI
				g.move=Vector2.UP
				g.mist=92
				app.world.reset_view(s,1)
				app.ui.toast("巡夜人视角    /    打火机无法阻止靠近")
			324:
				s.use(p,"lamp",4)
				g.move=Vector2.ZERO
				app.ui.toast("接通顶灯    /    驱散雾气，逼它退开")
		for tick in 2:
			app.session.step(1.0/60)
		var slot=app.session.slot
		app.world.local_pos=s.players[slot].pos
		app.world.render(s,slot,frame/30.0,1.0/30)
		await process_frame
	print("REEL retreats=",s.scores.retreats)
	app.sound.stop_all()
	quit()
