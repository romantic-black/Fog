extends "res://scripts/district.gd"

const COATS=["16292b","995124","415f72","713532","505137"]
const BONE="c6c5ac"
var cam:Camera3D
var ear:AudioListener3D
var actors=[]
var imprints=[]
var waves=[]
var wards=[]
var hands:Node3D
var ember:Node3D
var cap:Node3D
var matchlight:OmniLight3D
var backlight:OmniLight3D
var poster:OmniLight3D
var fogbank:Node3D
var clouds=[]
var pipe:Node3D
var tunnel_glow:OmniLight3D
var flying={}
var fragments=[]
var bob=0.0
var shake=0.0
var face_yaw=0.0
var face_pitch=0.0
var local_pos=Vector2.ZERO
var mouse_sway=Vector2.ZERO
var threat=0.0
var hand_pose=0.0
var outside_duct=true

func setup(world):
	build(world)
	cam=Camera3D.new()
	cam.near=0.035
	cam.far=65
	cam.fov=72
	add_child(cam)
	cam.current=true
	ear=AudioListener3D.new()
	add_child(ear)
	ear.make_current()
	for i in 5:
		actors.append(_actor(i))
		imprints.append(_imprint_model())
	for j in Harbor.LIGHTS.size():
		var n=pivot(acoustic,Harbor.xyz(Harbor.LIGHTS[j]))
		wards.append(n)
		for k in 48:
			var a=k*TAU/48.0
			var pt=Vector3(0,0.027,3.91).rotated(Vector3.UP,a)
			part(n,"box",pt,Vector3(0.416,0.031,0.052),"fc7644",1.4,Vector3(0,a,0))
			if k%4==0:
				part(n,"box",pt+Vector3.UP*0.46,Vector3(0.034,0.92,0.038),"c15230",0.68)
		glow(n,Vector3.UP*2.7,"ef682c",4.4,0.56)
		part(n,"tube",Vector3.UP*2.92,Vector3(0.87,0.08,0.87),AMBER,2.0)
	_hand()
	_duct_view()
	backlight=lamp(self,Vector3.ZERO,"69c8dd",1.8,3.9)
	poster=lamp(self,Vector3(-2.07,2.21,16.1),"90c8cd",1.7,3.8)
	fogbank=pivot(self)
	for k in 24:
		clouds.append(haze(fogbank,Vector3.ZERO,Vector2(2.0+fmod(k*1.3,2.0),1.45+fmod(k*0.28,1.14)),vapour_mat))

func _imprint_model() -> Dictionary:
	var root=pivot(acoustic)
	var m=ShaderMaterial.new()
	m.shader=preload("res://scripts/imprint.gdshader")
	m.render_priority=8
	# A frozen footfall, with no clothing, facial features or live tracking.
	part(root,"egg",Vector3(0,1.68,-0.066),Vector3(0.275,0.336,0.298),m)
	_limb(root,m,Vector3(0,1.59,-0.041),Vector3(0,1.452,-0.02),0.158)
	part(root,"egg",Vector3(0,1.373,-0.013),Vector3(0.546,0.315,0.324),m)
	part(root,"shade",Vector3(0,1.168,0),Vector3(0.465,0.475,0.344),m,0,Vector3(PI,0,0))
	part(root,"egg",Vector3(0,0.942,0),Vector3(0.398,0.318,0.331),m)
	for side in [-1,1]:
		var hip=Vector3(0.103*side,0.94,0)
		var knee=Vector3(0.136*side,0.53,-0.114+side*0.163)
		var foot=Vector3(0.166*side,0.117,0.098+side*0.302)
		_limb(root,m,hip,knee,0.177)
		_limb(root,m,knee,foot,0.135)
		part(root,"egg",foot+Vector3(0,-0.047,-0.067),Vector3(0.135,0.118,0.28),m)
		var shoulder=Vector3(0.217*side,1.392,0)
		var elbow=Vector3(0.296*side,1.117,0.098-side*0.189)
		var hand=Vector3(0.338*side,0.947+0.089*side,-0.102-side*0.255)
		_limb(root,m,shoulder,elbow,0.146)
		_limb(root,m,elbow,hand,0.105)
		part(root,"egg",hand,Vector3(0.119,0.145,0.104),m)
	root.hide()
	return {"base":root,"shader":m}

func _limb(root:Node3D,m:Material,a:Vector3,b:Vector3,width:float):
	var d=b-a
	var mesh=CapsuleMesh.new()
	mesh.radius=width*0.5
	mesh.height=d.length()+width*0.62
	mesh.radial_segments=10
	mesh.rings=4
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=m
	n.position=(a+b)/2.0
	n.quaternion=Quaternion(Vector3.UP,d.normalized())
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)

func echo_wave(pt:Vector2,kind:String,gain:float):
	if gain<=0 or kind in ["hit","toss","note"]:
		return
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test=true
	m.disable_fog=true
	m.render_priority=6
	var tint=Color("60c8cc") if kind not in ["talk","step","wood","knock"] else Color("ffa663")
	var root=pivot(acoustic,Harbor.xyz(pt,0.07 if kind not in ["talk","grate"] else 0.96))
	for n in 2:
		var a=MeshInstance3D.new()
		var torus=TorusMesh.new()
		torus.inner_radius=0.965
		torus.outer_radius=1.0
		torus.rings=32
		torus.ring_segments=5
		a.mesh=torus
		a.material_override=m
		a.position.y=n*0.135
		a.scale*=1.0-n*0.25
		root.add_child(a)
	waves.append({"base":root,"life":0.91,"mat":m,"tint":tint,"gain":gain})

func _update_waves(dt:float):
	for i in range(waves.size()-1,-1,-1):
		var wave=waves[i]
		wave.life-=dt
		if wave.life<=0:
			wave.base.queue_free()
			waves.remove_at(i)
			continue
		wave.mat.albedo_color=Color(wave.tint,wave.life*(0.6+wave.gain*0.39))
		wave.base.scale=Vector3.ONE*(0.38+(1.0-wave.life)*1.89)

func _hand():
	hands=pivot(cam)
	var brass="795732"
	var glove="201b19"
	# Small brass wick lighter held between a gloved thumb and curled fingers.
	part(hands,"egg",Vector3(-0.043,-0.1,0.044),Vector3(0.147,0.17,0.14),glove)
	part(hands,"tube",Vector3(-0.067,-0.19,0.123),Vector3(0.157,0.245,0.152),"4b3524",0,Vector3(-0.68,0,-0.17))
	part(hands,"box",Vector3.ZERO,Vector3(0.077,0.131,0.044),brass)
	part(hands,"box",Vector3(0,0,0.023),Vector3(0.063,0.104,0.005),"674021")
	for j in 3:
		part(hands,"egg",Vector3(0.008,-0.074+j*0.032,-0.004),Vector3(0.138,0.044,0.082),glove,0,Vector3(0,0,0.12*j))
	part(hands,"egg",Vector3(-0.047,-0.019,0.041),Vector3(0.055,0.122,0.052),"594733",0,Vector3(0,0,-0.36))
	part(hands,"box",Vector3(0,0.087,0),Vector3(0.059,0.049,0.033),"53483a")
	for j in range(-1,2):
		for k in 2:
			part(hands,"tube",Vector3(j*0.017,0.077+k*0.019,0.018),Vector3(0.009,0.004,0.009),IRON,0,Vector3(PI/2,0,0))
	cap=pivot(hands,Vector3(-0.037,0.063,0))
	part(cap,"box",Vector3(0.036,0.029,0),Vector3(0.077,0.07,0.045),brass)
	part(cap,"box",Vector3(0.036,-0.005,0),Vector3(0.063,0.003,0.036),IRON)
	ember=pivot(hands,Vector3(0,0.107,0))
	part(ember,"egg",Vector3(0,0.014,0),Vector3(0.027,0.044,0.026),"ff9835",3.4)
	part(ember,"spike",Vector3(0.004,0.042,0),Vector3(0.025,0.06,0.024),"ffc045",3.6,Vector3(0,0,-0.14))
	part(ember,"egg",Vector3(0,0.014,0.008),Vector3(0.014,0.028,0.014),"fff4ac",4)
	glow(ember,Vector3.UP*0.014,"ff8c2c",0.46,0.68)
	for child in hands.find_children("*","MeshInstance3D",true,false):
		child.layers=2
		child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	matchlight=lamp(cam,Vector3(-0.172,-0.055,-0.25),"ffb66c",1.63,4.15)
	matchlight.shadow_enabled=true
	matchlight.light_cull_mask=1
	var wick_glow=lamp(ember,Vector3(0.025,0.04,0.09),"ffad5f",0.14,0.52)
	wick_glow.omni_attenuation=0.7
	wick_glow.light_cull_mask=2
	matchlight.shadow_bias=0.023
	matchlight.shadow_normal_bias=0.48
	matchlight.omni_attenuation=1.21

func _duct_view():
	pipe=pivot(self,Vector3(0,-27,0))
	for side in [-1,1]:
		part(pipe,"box",Vector3(side*1.09,0,-8),Vector3(0.07,2.14,32),TRIM)
		part(pipe,"box",Vector3(0,side*1.07,-8),Vector3(2.19,0.075,32),"303b3f")
	for k in range(-2,16):
		for side in [-1,1]:
			part(pipe,"box",Vector3(side*1.05,0,-k*1.35),Vector3(0.12,2.08,0.067),IRON)
			part(pipe,"box",Vector3(0,side*1.02,-k*1.35),Vector3(2.11,0.126,0.067),IRON)
			if k%3==0:
				part(pipe,"box",Vector3(side*0.976,0.45,-k*1.35),Vector3(0.05,0.074,0.42),"99724a",0.62)
	for i in range(-6,7):
		part(pipe,"box",Vector3(0,i*0.16,-13.78),Vector3(2.17,0.096,0.06),IRON)
	part(pipe,"box",Vector3(0,0,-13.9),Vector3(2.24,2.21,0.03),"4b8081",0.71)
	tunnel_glow=lamp(pipe,Vector3.ZERO,"a5c9ce",1.45,5.1)
	pipe.hide()

func _actor(id:int) -> Dictionary:
	var base=pivot(self)
	var body=pivot(base)
	var ghost=id==0
	var coat=COATS[id]
	var legs=[]
	var arms=[]
	for side in [-1,1]:
		var leg=pivot(body,Vector3(side*0.13,0.88,0))
		legs.append(leg)
		part(leg,"tube",Vector3(0,-0.33,0),Vector3(0.21,0.72,0.22),"1c2930")
		part(leg,"box",Vector3(0,-0.724,0),Vector3(0.207,0.25,0.245),IRON)
		part(leg,"box",Vector3(0,-0.8,-0.047),Vector3(0.215,0.15,0.362),"151e1d")
		var arm=pivot(body,Vector3(side*0.318,1.426,0))
		arms.append(arm)
		part(arm,"egg",Vector3(0,-0.2,0),Vector3(0.218,0.61,0.236),coat)
		part(arm,"tube",Vector3(0,-0.36,0),Vector3(0.201,0.064,0.216),BONE,0.15)
		part(arm,"tube",Vector3(0,-0.535,-0.07),Vector3(0.15,0.41,0.17),coat,0,Vector3(0.36,0,0))
		part(arm,"egg",Vector3(0,-0.735,-0.158),Vector3(0.17,0.225,0.203),IRON)
		if ghost:
			arm.scale.y=1.32
			for j in 4:
				part(arm,"spike",Vector3((j-1.5)*0.046,-0.88,-0.24),Vector3(0.053,0.284,0.054),BONE,0,Vector3(PI+0.55,0,0))
	part(body,"shade",Vector3(0,1.1,0),Vector3(0.69,0.76,0.49),coat)
	part(body,"egg",Vector3(0,1.35,0),Vector3(0.76,0.46,0.45),coat)
	part(body,"tube",Vector3(0,0.96,0),Vector3(0.579,0.095,0.449),IRON)
	var head=pivot(body,Vector3(0,1.635,-0.06))
	if ghost:
		part(body,"shade",Vector3(0,0.705,0.048),Vector3(0.922,0.935,0.58),coat)
		part(body,"shade",Vector3(0,1.426,0),Vector3(0.92,0.29,0.71),"344748")
		part(head,"egg",Vector3.ZERO,Vector3(0.59,0.62,0.58),"0c1a1d")
		# Tide-stained ceramic mask, split down the middle.
		for side in [-1,1]:
			var offset=Vector3(side*0.104,0.005,-0.247)
			part(head,"egg",offset,Vector3(0.201,0.414,0.127),BONE,0.16,Vector3(0,side*-0.28,side*-0.19))
			part(head,"egg",offset+Vector3(0,0.054,-0.057),Vector3(0.127,0.061,0.04),"0c0c0c")
			part(head,"egg",offset+Vector3(0,0.055,-0.078),Vector3(0.027,0.026,0.025),"ff561c",3.9)
			part(head,"box",offset+Vector3(-side*0.018,-0.042,-0.062),Vector3(0.021,0.155,0.02),"542b20")
			for j in 5:
				part(body,"spike",Vector3(side*(0.11+j*0.065),0.53,0.2-j*0.021),Vector3(0.133,0.88+j*0.091,0.21),"1f3437",0,Vector3(2.94,0,side*0.14))
		part(head,"shade",Vector3(0,0.242,0),Vector3(0.98,0.21,0.95),"374547")
		part(head,"tube",Vector3(0,0.342,0),Vector3(0.49,0.104,0.45),IRON)
		part(head,"tube",Vector3(0,0.194,0),Vector3(0.79,0.039,0.79),"a47747")
		for j in 5:
			part(head,"box",Vector3((j-2)*0.029,-0.114,-0.31),Vector3(0.014,0.084,0.022),IRON)
		body.scale=Vector3(1.12,1.16,1.12)
	else:
		part(head,"egg",Vector3.ZERO,Vector3(0.415,0.454,0.419),"b77c5d")
		part(head,"egg",Vector3(0,0.127,0),Vector3(0.47,0.332,0.466),coat)
		part(head,"tube",Vector3(0,0.113,-0.058),Vector3(0.5,0.05,0.54),coat)
		part(head,"box",Vector3(0,0.02,-0.173),Vector3(0.336,0.112,0.083),IRON)
		part(head,"box",Vector3(0,0.024,-0.221),Vector3(0.287,0.054,0.016),"92bcc8",0.32)
		part(head,"egg",Vector3(0,-0.103,-0.148),Vector3(0.27,0.21,0.185),"344452")
		part(body,"box",Vector3(0,1.277,0.24),Vector3(0.46,0.515,0.21),IRON)
		for z in [-0.22,0.355]:
			part(body,"box",Vector3(0,1.29,z),Vector3(0.428,0.075,0.028),"fff9db",0.38)
		part(body,"box",Vector3(0.24,0.91,-0.088),Vector3(0.153,0.207,0.205),"49332a")
	var wick=pivot(arms[0],Vector3(0,-0.798,-0.061))
	part(wick,"box",Vector3.ZERO,Vector3(0.078,0.13,0.048),"a66f3a")
	part(wick,"egg",Vector3(0,-0.035,0.086),Vector3(0.033,0.06,0.056),"ffc868",3.9)
	glow(wick,Vector3(0,-0.035,0.086),"ff963c",0.59,0.76)
	var light=lamp(wick,Vector3(0,-0.093,0.16),"ffba67",1.02,2.94)
	var fuse=pivot(body,Vector3(-0.272,0.922,0.056))
	part(fuse,"tube",Vector3.ZERO,Vector3(0.118,0.3,0.118),AMBER,0.52)
	for h in [-0.14,0.14]:
		part(fuse,"tube",Vector3(0,h,0),Vector3(0.142,0.063,0.142),RUST)
	return {"base":base,"body":body,"legs":legs,"arms":arms,"head":head,"light":light,"wick":wick,"fuse":fuse,"phase":0.0}

func _mist(at:Vector3,t:float,amount:float):
	fogbank.position=at
	fogbank.scale=Vector3.ONE*(0.29+amount*0.98)
	for k in clouds.size():
		var a=2.31*k+t*(0.19+k%4*0.054)
		var r=0.39+0.27*(k%6)+0.31*sin(k+t*0.7)
		clouds[k].position=Vector3(sin(a)*r,0.19+0.26*(k%5)+0.24*sin(0.78*t+k),cos(a)*r)
		clouds[k].visible=k<8+16*amount

func at_menu(s,t:float,dt:float):
	animate(s,dt,t,false)
	hands.hide()
	matchlight.hide()
	pipe.hide()
	backlight.hide()
	poster.show()
	fogbank.show()
	threat=0
	cam.fov=61
	cam.position=Vector3(-1.02+sin(t*0.23)*0.08,1.36,13.21)
	cam.look_at_from_position(cam.position,Vector3(1.36,1.55+0.059*sin(t*0.69),21.35))
	for i in actors.size():
		actors[i].base.visible=i==0
	var a=actors[0]
	a.wick.hide()
	a.fuse.hide()
	a.base.position=Vector3(-1.45,0.015,16.54)
	a.base.rotation=Vector3(0,-0.25,0)
	a.body.rotation=Vector3(0.094,0,0.038)
	a.body.position=Vector3.ZERO
	a.head.rotation=Vector3(0.12,0.22*sin(t*0.57),0.16+0.09*sin(t))
	a.arms[0].rotation.x=0.24+sin(t*1.39)*0.094
	a.arms[1].rotation.x=0.37
	_mist(a.base.position,t,0.82)

func reset_view(s,slot:int):
	var me=s.players[slot]
	face_yaw=me.yaw
	face_pitch=0.0
	local_pos=me.pos
	bob=0.0
	shake=0.0
	threat=0
	hand_pose=0
	mouse_sway=Vector2.ZERO
	for i in s.players.size():
		actors[i].base.position=Harbor.xyz(s.players[i].pos)
		actors[i].base.rotation=Vector3(0,s.players[i].yaw,0)
		actors[i].body.rotation=Vector3.ZERO
		actors[i].phase=0
	for node in flying.values():
		node.queue_free()
	flying.clear()
	for bit in fragments:
		bit.node.queue_free()
	fragments.clear()
	for w in waves:
		w.base.queue_free()
	waves.clear()

func _hunter_camera(s,me,t:float,dt:float):
	var dir=Harbor.forward(face_yaw)
	var right=Vector2(-dir.y,dir.x)
	var back=right*1.31-dir*3.35
	var length=1.0
	# Pull in the camera along the shoulder boom before it crosses a wall.
	for j in range(1,25):
		if land.camera_blocked(local_pos+back*(j/24.0),s.opened):
			length=(j-1)/24.0
			break
	var lift=maxf(0,1.0-length*2.32)
	var head=Harbor.xyz(local_pos+back*length,clampf(2.45-face_pitch*0.53+lift*0.87,2.18,3.36))
	cam.position=head
	cam.rotation=Vector3(-0.245+clampf(face_pitch*0.58,-0.45,0.47)-lift*0.37,face_yaw+atan2(1.31*length,3.35*length+4.6),sin(26*t)*0.015*me.pain)
	cam.fov=lerpf(cam.fov,84 if me.burst>0 else 72,minf(1,dt*9))
	backlight.position=Harbor.xyz(local_pos-dir*1.55,2.54)
	backlight.visible=true
	actors[0].base.visible=true
	actors[0].base.position=Harbor.xyz(local_pos)
	actors[0].base.rotation.y=face_yaw
	for j in wards.size():
		wards[j].visible=s.lamps[j].on>0
	for j in range(1,imprints.size()):
		var echo=imprints[j]
		echo.base.visible=j<s.players.size() and s.players[j].echo>0 and s.players[j].vent<0
		if echo.base.visible:
			var q=s.players[j]
			echo.base.position=Harbor.xyz(q.echo_pos)
			echo.base.rotation.y=q.echo_yaw
			echo.shader.set_shader_parameter("visibility",clampf(q.echo/0.23,0,1))

func _human_camera(me,t:float,dt:float):
	var pace=minf(1,me.speed/1.9)
	var duck=0.49 if me.keys&2 else 0.0
	var h=1.59-duck if me.hp>0 else 0.46
	var prev_y=cam.position.y if cam.position.y>0 else h
	cam.position=Harbor.xyz(local_pos,lerpf(prev_y,h,minf(1,dt*13))+sin(bob)*pace*0.004)
	cam.rotation=Vector3(face_pitch,face_yaw,cos(bob*0.5)*0.009*pace+sin(t*41)*shake*0.045)
	cam.fov=lerpf(cam.fov,76 if me.speed>2.6 else 69,minf(1,dt*8))
	backlight.hide()
	hands.visible=me.hp>0
	matchlight.visible=me.lit
	ember.visible=me.lit
	var flicker=sin(t*27)+sin(t*38.1)*0.36
	matchlight.light_energy=1.61+flicker*0.11
	ember.scale.y=1.0+0.11*flicker
	ember.rotation.z=0.11*sin(18*t)-0.068*pace
	cap.rotation.z=lerpf(cap.rotation.z,2.22 if me.lit else 0.0,minf(dt*22,1))
	hand_pose=lerpf(hand_pose,0 if me.lit else 0.114,minf(1,dt*10))
	hands.position=Vector3(-0.25+0.009*sin(bob*0.5)*pace+mouse_sway.x,-0.241+0.01*cos(bob)*pace+mouse_sway.y-me.swing*0.27-hand_pose,-0.472)
	hands.rotation=Vector3(-0.08,-0.35,-0.08)

func _crawl(me,t:float):
	outside_duct=false
	pipe.show()
	real.hide()
	acoustic.hide()
	fogbank.hide()
	hands.hide()
	matchlight.hide()
	backlight.hide()
	for a in actors:
		a.base.hide()
	var z=-10.6*me.progress
	cam.position=Vector3(0,-27.13+0.039*sin(t*7),z)
	cam.rotation=Vector3(0.042,0,0.02*sin(t*3.7))
	cam.fov=70
	tunnel_glow.position=Vector3(0,0,z-1.2)
	tunnel_glow.light_color=Color("679dbb" if me.id==0 else "ffa765")
	if me.id==0:
		var a=actors[0]
		a.base.show()
		a.base.position=Vector3(-0.34,-26.32,z-2.37)
		a.body.rotation.x=1.46
		a.base.rotation=Vector3(0,PI,PI)
		a.arms[0].rotation.x=sin(t*6)*0.58
		a.arms[1].rotation.x=-sin(t*6)*0.58

func render(s,slot:int,t:float,dt:float):
	animate(s,dt,t,slot==0)
	_update_debris(dt)
	_update_waves(dt)
	var me=s.players[slot]
	var g=s.players[0]
	var ghost=slot==0
	poster.hide()
	ear.position=Harbor.xyz(local_pos,1.54)
	ear.rotation.y=face_yaw
	if me.vent>=0:
		_crawl(me,t)
		return
	if not outside_duct:
		outside_duct=true
		actors[0].base.rotation=Vector3(0,g.yaw,0)
		actors[0].body.rotation=Vector3.ZERO
		actors[0].base.position=Harbor.xyz(g.pos)
	pipe.hide()
	bob+=dt*me.speed*3.45
	shake=maxf(0,shake-dt*1.6)
	mouse_sway=mouse_sway.lerp(Vector2.ZERO,clampf(dt*10,0,1))
	hands.hide()
	matchlight.hide()
	if ghost:
		_hunter_camera(s,me,t,dt)
	else:
		_human_camera(me,t,dt)
	var danger=0.0
	if not s.practice and not ghost and g.vent<0 and land.clear(me.pos,g.pos,s.opened):
		danger=clampf(1.0-me.pos.distance_to(g.pos)/8.5,0,1)*(0.37+g.mist*0.0063)
	threat=lerpf(threat,danger,minf(dt*4,1))
	for i in actors.size():
		var a=actors[i]
		if ghost and i==0:
			pass
		else:
			a.base.visible=not ghost and i<s.players.size() and slot!=i and not (i==0 and s.practice) and s.players[i].vent<0
		if not a.base.visible:
			continue
		var p=s.players[i]
		if not ghost:
			var dest=Harbor.xyz(p.pos)
			a.base.position=a.base.position.lerp(dest,1.0 if a.base.position.distance_to(dest)>2 else minf(1,dt*19))
			a.base.rotation=Vector3(0,lerp_angle(a.base.rotation.y,p.yaw,minf(1,dt*15)),0)
		var down:bool=i>0 and p.hp<=0
		var bend=(0.14+p.burst*0.94-p.pain*0.22) if i==0 else 0.0
		a.body.rotation.x=lerpf(a.body.rotation.x,1.38 if down else bend,minf(1,dt*11))
		a.body.position.y=0.17 if down else (-0.25 if i!=0 and p.keys&2 else 0.0)
		a.head.rotation=Vector3(p.pitch*0.48,0,0.16*sin(t*1.12) if i==0 else 0.0)
		a.phase+=dt*p.speed*3.05
		for k in 2:
			var swing=sin(a.phase+k*PI)*minf(1,p.speed/1.67)
			a.legs[k].rotation.x=swing*0.53
			a.arms[k].rotation.x=1.37 if k==0 and p.lit else (0.23-0.31*swing+p.swing*2.45)
		a.wick.visible=p.lit
		a.fuse.visible=p.fuse
	fogbank.visible=not s.practice and g.vent<0
	if fogbank.visible:
		_mist(actors[0].base.position,t,(0.34 if ghost else 1.0)*g.mist/100.0)
	var live=[]
	for b in s.shots:
		live.append(b.id)
		if not flying.has(b.id):
			flying[b.id]=prop(real,"glass")
		flying[b.id].position=Harbor.xyz(b.pos,b.height)
		flying[b.id].rotation.z=t*9
	for id in flying.keys():
		if not live.has(id):
			flying[id].queue_free()
			flying.erase(id)

func shatter(point:Vector2):
	var start=Harbor.xyz(point,0.18)
	for i in 16:
		var dir=Vector3(rng.randf_range(-2,2),rng.randf_range(0.2,3.9),rng.randf_range(-2,2))
		var node=part(real,"box",start,Vector3(0.034,0.11,0.024),"72ccb7",0.8)
		node.rotation=dir
		fragments.append({"node":node,"v":dir,"life":rng.randf_range(0.48,1.15)})

func _update_debris(dt:float):
	for i in range(fragments.size()-1,-1,-1):
		var bit=fragments[i]
		bit.life-=dt
		if bit.life<=0:
			bit.node.queue_free()
			fragments.remove_at(i)
			continue
		bit.v.y-=dt*12.8
		var node=bit.node
		node.position+=bit.v*dt
		if node.position.y<0.06:
			node.position.y=0.06
			bit.v.y=absf(bit.v.y)*0.32
			bit.v*=0.7
		node.rotate_x(6*dt)
		if bit.life<0.24:
			node.scale*=pow(0.83,dt*60)
