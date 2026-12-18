extends "res://scripts/district.gd"

const COATS=["11252c","e78331","4083a6","b5473a","79a452"]
const BONE="c6c5ac"
var cam:Camera3D
var actors=[]
var hands:Node3D
var claws:Node3D
var beam:SpotLight3D
var flash_lens:Node3D
var beam_fill:OmniLight3D
var flying={}
var fragments=[]
var bob=0.0
var shake=0.0
var tilt=0.0
var face_yaw=0.0
var face_pitch=0.0
var local_pos=Vector2.ZERO
var mouse_sway=Vector2.ZERO

func setup(world):
	build(world)
	cam=Camera3D.new()
	cam.near=0.035
	cam.far=77
	cam.fov=73
	add_child(cam)
	cam.current=true
	for i in 5:
		actors.append(_actor(i))
	_first_person()

func _spot(parent:Node3D,where:Vector3,local:bool) -> SpotLight3D:
	var light=SpotLight3D.new()
	light.light_color=Color("ffefd5")
	light.light_energy=5.8 if local else 3.15
	light.spot_angle=28
	light.spot_angle_attenuation=0.95
	light.spot_range=14.0
	light.spot_attenuation=1.1
	light.position=where
	light.shadow_enabled=local
	light.shadow_bias=0.055
	light.shadow_normal_bias=0.75
	light.light_cull_mask=1
	parent.add_child(light)
	return light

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
	var torch=pivot(arms[1],Vector3(0,-0.79,-0.144))
	part(torch,"tube",Vector3.ZERO,Vector3(0.118,0.31,0.118),IRON)
	part(torch,"shade",Vector3(0,-0.143,0),Vector3(0.166,0.13,0.166),TRIM)
	var lens=glow(torch,Vector3(0,-0.24,0),"ffedba",1.06,0.98)
	var light=_spot(body,Vector3(0.303,1.398,-0.982),false)
	var fuse=pivot(body,Vector3(-0.272,0.922,0.056))
	part(fuse,"tube",Vector3.ZERO,Vector3(0.118,0.3,0.118),AMBER,1.12)
	for h in [-0.14,0.14]:
		part(fuse,"tube",Vector3(0,h,0),Vector3(0.142,0.063,0.142),RUST)
	return {"base":base,"body":body,"legs":legs,"arms":arms,"head":head,"light":light,"lens":lens,"torch":torch,"fuse":fuse,"phase":0.0}

func _first_person():
	hands=pivot(cam,Vector3(0.263,-0.24,-0.405))
	for layer in [[0.28,0.31,0.136,"ac5c26"],[0.116,0.085,0.139,IRON],[0.065,0.046,0.14,"dd923b"],[-0.02,0.149,0.151,IRON],[-0.131,0.056,0.174,"526067"]]:
		part(hands,"tube",Vector3(0,0,layer[0]),Vector3(layer[2],layer[1],layer[2]),layer[3],0.09,Vector3(PI/2,0,0))
	part(hands,"egg",Vector3(0,-0.058,0.077),Vector3(0.179,0.153,0.181),"392d26",0.1)
	part(hands,"box",Vector3(0,0.062,0.039),Vector3(0.041,0.029,0.068),IRON)
	for j in 6:
		part(hands,"tube",Vector3(0,0,-0.083+j*0.018),Vector3(0.155,0.007,0.155),"2c3e42",0.12,Vector3(PI/2,0,0))
	flash_lens=part(hands,"tube",Vector3(0,0,-0.136),Vector3(0.181,0.009,0.181),"ffe2a3",1.55,Vector3(PI/2,0,0))
	hands.rotation=Vector3(0.17,0.21,0)
	claws=pivot(cam)
	for side in [-1,1]:
		var hand=pivot(claws,Vector3(0.45*side,-0.28,-0.536))
		hand.rotation=Vector3(0,0.38*side,0.58*side)
		part(hand,"egg",Vector3(0,0,0.05),Vector3(0.185,0.111,0.303),IRON)
		for j in 4:
			part(hand,"spike",Vector3((j-1.5)*0.04,0.056,-0.125-0.022*j),Vector3(0.041,0.247,0.041),BONE,0.09,Vector3(-0.997,0,0))
	for root in [hands,claws]:
		for child in root.find_children("*","MeshInstance3D",true,false):
			child.layers=2
			child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam=_spot(cam,Vector3(0.11,-0.08,0),true)
	beam_fill=lamp(cam,Vector3(0,0,0),"ffdfb5",0.6,2.6)

func at_menu(s,t:float,dt:float):
	animate(s,dt,t,false)
	hands.hide()
	claws.hide()
	beam.hide()
	beam_fill.hide()
	cam.fov=64
	cam.position=Vector3(-0.7+sin(t*0.26)*0.09,1.39,9.5)
	cam.look_at_from_position(cam.position,Vector3(-4.6,2.2+0.046*sin(t),0))
	for i in actors.size():
		actors[i].base.visible=i==0
	var a=actors[0]
	a.light.hide()
	a.lens.hide()
	a.torch.hide()
	a.fuse.hide()
	a.base.position=Vector3(-0.03,0.01,6.55)
	a.base.rotation.y=PI-0.47
	a.body.rotation=Vector3(0.1,0,0.027)
	a.head.rotation=Vector3(0.049,sin(t*0.55)*0.28,0.11+sin(t*0.79)*0.08)
	a.arms[0].rotation.x=0.18+sin(t*1.5)*0.085
	a.arms[1].rotation.x=0.37

func reset_view(s,slot:int):
	var me=s.players[slot]
	face_yaw=me.yaw
	face_pitch=0.0
	local_pos=me.pos
	bob=0.0
	shake=0.0
	mouse_sway=Vector2.ZERO
	for i in s.players.size():
		actors[i].base.position=Harbor.xyz(s.players[i].pos)
		actors[i].base.rotation.y=s.players[i].yaw
		actors[i].phase=0
	for node in flying.values():
		node.queue_free()
	flying.clear()
	for bit in fragments:
		bit.node.queue_free()
	fragments.clear()

func render(s,slot:int,t:float,dt:float):
	animate(s,dt,t,slot==0)
	_update_debris(dt)
	var me=s.players[slot]
	var ghost=slot==0
	bob+=dt*me.speed*2.95
	var pace=minf(1,me.speed/2.35)
	var duck=0.45 if not ghost and me.keys&s.SNEAK else 0.0
	var h=1.87 if ghost else (1.61-duck if me.hp>0 else 0.52)
	var head_y=lerpf(cam.position.y,h,clampf(dt*13,0,1))
	cam.position=Harbor.xyz(local_pos,head_y+sin(bob)*pace*0.006)
	cam.rotation=Vector3(face_pitch,face_yaw,cos(bob*0.5)*0.011*pace+sin(t*41)*shake*0.04)
	cam.fov=lerpf(cam.fov,81 if me.speed>4.7 else 72,minf(1,dt*8))
	shake=maxf(0,shake-dt*2)
	mouse_sway=mouse_sway.lerp(Vector2.ZERO,clampf(dt*10,0,1))
	beam.visible=me.lit
	beam_fill.visible=me.lit
	beam.rotation=Vector3(-0.035,0.024,0)
	hands.visible=not ghost and me.torch and me.hp>0
	flash_lens.visible=me.lit
	claws.visible=ghost and me.stun<=0
	hands.position=Vector3(0.271+0.018*sin(bob*0.5)*pace+mouse_sway.x,-0.227+0.016*cos(bob)*pace+mouse_sway.y-me.swing*0.32,-0.405)
	claws.position=Vector3(0,0.02*sin(t*2.5)+me.swing*0.38,-me.swing*0.6)
	for i in actors.size():
		var a=actors[i]
		a.base.visible=i<s.players.size() and slot!=i and not (i==0 and s.practice)
		if not a.base.visible:
			continue
		var p=s.players[i]
		var dist=local_pos.distance_to(p.pos)
		if (ghost and dist>(6.8 if p.lit else (3.3 if p.keys&s.SNEAK else 5.1))) or p.stun>0:
			a.base.hide()
			continue
		var dest=Harbor.xyz(p.pos)
		a.base.position=a.base.position.lerp(dest,1.0 if a.base.position.distance_to(dest)>3 else minf(1,dt*18))
		a.base.rotation.y=lerp_angle(a.base.rotation.y,p.yaw,minf(1,dt*15))
		var down:bool=i>0 and p.hp<=0
		a.body.rotation.x=lerpf(a.body.rotation.x,1.38 if down else (0.12 if i==0 else 0.0),minf(1,dt*10))
		a.body.position.y=0.17 if down else (-0.22 if p.keys&s.SNEAK else 0.0)
		a.head.rotation=Vector3(p.pitch,0,0.12*sin(t*1.2) if i==0 else 0.0)
		a.phase+=dt*p.speed*2.69
		for k in 2:
			var swing=sin(a.phase+k*PI)*minf(1,p.speed/2)
			a.legs[k].rotation.x=swing*0.58
			a.arms[k].rotation.x=1.42 if k==1 and p.lit else (0.27-0.32*swing+p.swing*2.65)
		a.light.visible=p.lit
		a.torch.visible=p.torch
		a.fuse.visible=p.fuse
		a.light.rotation.x=p.pitch
		a.lens.visible=p.lit
	var live=[]
	for b in s.shots:
		live.append(b.id)
		if not flying.has(b.id):
			flying[b.id]=prop(self,"glass")
		flying[b.id].position=Harbor.xyz(b.pos,b.height)
		flying[b.id].rotation.z=t*9
	for id in flying.keys():
		if not live.has(id):
			flying[id].queue_free()
			flying.erase(id)

func scatter(point:Vector2,impact:String,note:String):
	var glass=impact=="glass"
	var spirit=note=="banish"
	var height=0.18 if glass else (1.5 if spirit else 3.38)
	var start=Harbor.xyz(point,height)
	var color="72ccb7" if glass else ("4bc5e7" if spirit else "ffae45")
	for i in (16 if glass else 26):
		var dir=Vector3(rng.randf_range(-2,2),rng.randf_range(0.2,3.9),rng.randf_range(-2,2))
		var node=part(self,"box",start,Vector3(0.034,0.11,0.024),color,0.8 if glass else 2.15)
		node.rotation=dir
		fragments.append({"node":node,"v":dir,"life":rng.randf_range(0.48,1.15),"spirit":spirit})

func _update_debris(dt:float):
	for i in range(fragments.size()-1,-1,-1):
		var bit=fragments[i]
		bit.life-=dt
		if bit.life<=0:
			bit.node.queue_free()
			fragments.remove_at(i)
			continue
		bit.v.y-=dt*(1.0 if bit.spirit else 12.8)
		var node=bit.node
		node.position+=bit.v*dt
		if node.position.y<0.06:
			node.position.y=0.06
			bit.v.y=absf(bit.v.y)*0.32
			bit.v*=0.7
		node.rotate_x(6*dt)
		if bit.life<0.24:
			node.scale*=pow(0.83,dt*60)
