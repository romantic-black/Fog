extends Node

const Harbor=preload("res://scripts/harbor.gd")
const Simulation=preload("res://scripts/round.gd")
const World=preload("res://scripts/scene.gd")
const Audio=preload("res://scripts/acoustics.gd")
const Radio=preload("res://scripts/radio.gd")
const Session=preload("res://scripts/session.gd")
const Interface=preload("res://scripts/interface.gd")
const MESSAGES={"fuse":"带回中央配电间，南侧装入","glass":"空瓶在手，按 Q 远投",
	"power":"保险丝已接通","gate":"南闸已通电","saved":"同伴被扶起","down":"有人倒下了",
	"blocked":"门口被挡住了","takeover":"玩家离线，AI 已接管"}

var land=Harbor.new()
var sim=Simulation.new(land)
var world=World.new()
var sound=Audio.new()
var voice=Radio.new()
var session=Session.new()
var ui=Interface.new()
var crew=2
var sensitivity=3
var elapsed=0.0
var automated=false

func _ready():
	get_tree().auto_accept_quit=false
	DisplayServer.window_set_min_size(Vector2i(960,540))
	world.name="Harbor"
	add_child(world)
	world.setup(land)
	add_child(sound)
	sound.setup()
	add_child(voice)
	session.name="Room"
	add_child(session)
	session.setup(sim,voice)
	sim.start([0,1])
	var canvas=CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(ui)
	ui.setup(self)
	session.changed.connect(func():ui.show_page("lobby"))
	session.began.connect(_start)
	session.cue.connect(_cue)
	session.ended.connect(func():ui.show_page("end"))
	session.left.connect(func(reason):
		_home()
		ui.toast("房间已满或已经开局" if reason=="busy" else "连接中断，请检查房主地址和网络"))
	world.at_menu(sim,elapsed,0)

func _start():
	world.reset_view(sim,session.slot)
	ui.show_page("play")
	ui.hit=0
	ui.toast("右键凝听，朝回声方向按左键扑抓" if session.slot==0 else ("安心探路，无追击、无倒计时" if sim.practice else "Ctrl 轻步    ·    Tab 平面图    ·    F 火机"))

func _home():
	session.disconnect_room()
	sim.start([0,1])
	world.reset_view(sim,1)
	ui.show_page("home")
	ui.expires=0.0
	ui.hit=0

func _cue(e:Array):
	sound.emit(e,sim,session.slot)
	if session.slot==0 and e[2]!=0 and e[3]>0:
		var gain=sim.sound_gain(0,e[1],e[3])
		if e[0]=="talk" and e[2]>0:
			gain=sim.earshot(e[2],0)
		world.echo_wave(e[1],e[0],gain)
	if e[0]=="glass":
		world.shatter(e[1])
	if e[0]=="hit" and e[2]==session.slot:
		ui.hit=1.0
		world.shake=1
	if e[4]!="" and MESSAGES.has(e[4]):
		if e[2]==session.slot or e[4] in ["power","gate","saved","down","takeover"]:
			ui.toast(MESSAGES[e[4]])

func choose(key:String):
	match key:
		"solo","lan","manual":
			if key=="manual":
				ui.help_from=ui.page
			ui.show_page(key)
		"home":_home()
		"back":ui.show_page(ui.help_from)
		"cancel":
			session.disconnect_room()
			ui.show_page("lan")
		"count":crew=crew%4+1
		"host":
			if session.host()!=OK:
				ui.toast("无法创建房间，UDP 24718 可能已被占用")
		"join":
			if session.join(ui.ip.text)==OK:
				ui.show_page("connecting")
			else:
				ui.toast("无法连接，请输入房主的 IP 地址")
		"role":session.toggle_role()
		"size":session.cycle_crew()
		"start":session.start_match()
		"human","ghost","safe":session.solo(key=="ghost",1 if key=="safe" else crew,key=="safe")
		"resume":ui.show_page("play")
		"again":
			if session.net:
				session.lobby()
			else:
				session.solo(session.slot==0,sim.players.size()-1,sim.practice)
		"sensitivity":sensitivity=sensitivity%6+1
		"sound":
			sound.muted=not sound.muted
			voice.muted=sound.muted
			ui.toast("声音已关闭" if sound.muted else "声音已开启")
		"quit":
			_shutdown()

func _shutdown():
	session.disconnect_room()
	sound.stop_all()
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	await get_tree().create_timer(0.24).timeout
	get_tree().quit()

func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not automated and ui.page=="play":
		ui.show_page("pause")

func _input(event:InputEvent):
	if not is_node_ready():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				match ui.page:
					"play":ui.show_page("pause")
					"pause":choose("resume")
					"manual":choose("back")
					"connecting":choose("cancel")
					"home":pass
					_:choose("home")
				return
			KEY_F11:
				var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
				return
			KEY_M:
				if not ui.ip.has_focus():
					choose("sound")
					return
	if ui.page!="play":
		ui.menu_input(event)
		return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		var amount=0.00075+0.00052*sensitivity
		world.face_yaw=wrapf(world.face_yaw-event.screen_relative.x*amount,-PI,PI)
		world.face_pitch=clampf(world.face_pitch-event.screen_relative.y*amount,-1.31,1.31)
		world.mouse_sway=(-event.screen_relative*0.00063).limit_length(0.03)
		return
	var action=0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:action=sim.USE
			KEY_Q:action=sim.THROW
			KEY_F:action=sim.FLAME
			KEY_G:action=sim.DROP
			KEY_SPACE:action=sim.KNOCK
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			action=sim.POUNCE if session.slot==0 else sim.USE
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			action=0 if session.slot==0 else sim.FLAME
	if action!=0:
		var p=sim.players[session.slot]
		if action==sim.THROW and p.glass==0:
			ui.toast("没有空瓶，靠近绿色玻璃瓶按 E 拾取")
		session.action(action,world.face_yaw,world.face_pitch)

func _axis(plus:Key,minus:Key) -> int:
	return int(Input.is_physical_key_pressed(plus))-int(Input.is_physical_key_pressed(minus))

func _physics_process(dt):
	if session.active and ui.page!="play" and not session.net:
		return
	if session.active and not session.finish_sent:
		var axis=Vector2.ZERO
		var keys=0
		if ui.page=="play":
			axis=Vector2(_axis(KEY_D,KEY_A),_axis(KEY_S,KEY_W)).limit_length()
			if Input.is_key_pressed(KEY_SHIFT):
				keys|=sim.RUN
			if Input.is_key_pressed(KEY_CTRL):
				keys|=sim.SNEAK
			if session.slot==0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				keys|=sim.LISTEN
		session.input_frame(axis,world.face_yaw,world.face_pitch,keys)
		var p=sim.players[session.slot]
		if not session.server and p.vent>=0:
			world.local_pos=p.pos
		elif not session.server:
			# Local movement prediction against the same walls as the server.
			var predicted=land.slide(world.local_pos,sim.velocity(p)*dt,sim.opened)
			var diff:Vector2=p.pos-predicted
			if diff.length()>0.92 or not land.clear(p.pos,predicted,sim.opened):
				world.local_pos=p.pos
			else:
				world.local_pos=land.slide(predicted,diff*minf(1,dt*10.0),sim.opened)
	session.step(dt)
	if session.active and session.server:
		world.local_pos=sim.players[session.slot].pos

func _process(dt):
	elapsed+=dt
	var live=session.active and ui.page=="play"
	if live:
		ui.map_open=Input.is_key_pressed(KEY_TAB)
	voice.transmit(live and session.net and Input.is_physical_key_pressed(KEY_V) and sim.can_talk(session.slot))
	sound.update_room(live and session.slot==0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if session.active:
		if live or session.net or ui.page=="end":
			world.render(sim,session.slot,elapsed,dt)
	else:
		world.at_menu(sim,elapsed,dt)
