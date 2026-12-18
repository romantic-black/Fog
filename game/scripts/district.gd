extends "res://scripts/kit.gd"

const Harbor=preload("res://scripts/harbor.gd")
const Facade=preload("res://scripts/quay.gdshader")
const IRON="1a3037"
const TRIM="39606a"
const RUST="8e5132"
const WOOD="674334"
const AMBER="ffab46"
const AQUA="69ffeb"
var land
var env:Environment
var shutters=[]
var switches=[]
var stock=[]
var gauge=[]
var gate:Node3D
var rotor:Node3D
var clock_lamp:OmniLight3D
var rain=[]
var rng=RandomNumberGenerator.new()

func build(world):
	land=world
	rng.seed=116
	_weather()
	var road=ShaderMaterial.new()
	road.shader=Facade
	box(Vector3(0,-0.12,0),Vector3(45,0.24,45),road)
	for obj in land.solids:
		var p=Harbor.xyz(obj.pos,obj.h*0.5)
		var sz=Vector3(obj.size.x,obj.h,obj.size.y)
		match obj.kind:
			"wall":
				_wall(p,sz,obj.wing)
			"tower":
				_clock(p,sz)
			"crate","cart":
				_crate(p,sz,obj.kind=="cart")
			"rack","counter":
				_shelf(p,sz,obj.wing)
			"divider","bench","stall":
				_furniture(p,sz,obj.kind,obj.wing)
			"rail":
				_rail(p,sz)
	for i in 4:
		_building(i)
	for d in land.doors:
		_shutter(d)
	for j in Harbor.SWITCHES.size():
		_beacon(j)
	for item in land.loot:
		_add_item(item)
	_south()
	_skyline()
	flush()

func _weather():
	var we=WorldEnvironment.new()
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("1a3548")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("afcfef")
	env.ambient_light_energy=0.19
	env.fog_enabled=true
	env.fog_light_color=Color("25485b")
	env.fog_light_energy=0.62
	env.fog_density=0.046
	env.fog_height=0.3
	env.fog_height_density=0.15
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.88
	we.environment=env
	add_child(we)
	var moon=DirectionalLight3D.new()
	moon.rotation_degrees=Vector3(-52,-39,0)
	moon.light_color=Color("87bad7")
	moon.light_energy=0.28
	moon.shadow_enabled=true
	moon.directional_shadow_max_distance=32
	moon.shadow_bias=0.08
	add_child(moon)
	for spot in [Vector3(0,5,0),Vector3(0,5,0),Vector3(-20.6,5,0),Vector3(20.6,5,0),Vector3(0,5,-20.6),Vector3(0,5,20.6)]:
		var wide=rain.size()==0 or rain.size()>=4
		var extent=Vector3(22,5,4.8) if wide else Vector3(4.8,5,22)
		if rain.size()>=2:
			extent=Vector3(22,5,1.5) if wide else Vector3(1.5,5,22)
		var drops=GPUParticles3D.new()
		var motion=ParticleProcessMaterial.new()
		motion.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		motion.emission_box_extents=extent
		motion.gravity=Vector3(0,-2,0)
		motion.direction=Vector3(0,-1,0)
		motion.spread=1.4
		motion.initial_velocity_min=11
		motion.initial_velocity_max=15
		drops.position=spot
		drops.amount=2400 if rain.size()<2 else 600
		drops.lifetime=0.8
		drops.preprocess=0.6
		drops.visibility_aabb=AABB(-extent-Vector3(1,7,1),extent*2+Vector3(2,8,2))
		var streak=BoxMesh.new()
		streak.size=Vector3(0.008,0.18,0.008)
		streak.material=mat("b9edff42",0.48)
		drops.draw_pass_1=streak
		drops.process_material=motion
		drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drops)
		rain.append(drops)

func _wall(p:Vector3,sz:Vector3,i:int):
	var across=sz.x>sz.z
	var axis=Vector3.RIGHT if across else Vector3.BACK
	var thick=Vector3.BACK if across else Vector3.RIGHT
	var length=maxf(sz.x,sz.z)
	box(p,sz,"536065")
	var paint=Harbor.TINTS[i]
	box(Vector3(p.x,0.68,p.z),axis*length+thick*0.355+Vector3.UP*1.36,paint)
	for h in [0.13,1.4,3.58]:
		box(Vector3(p.x,h,p.z),axis*length+thick*0.41+Vector3.UP*0.11,IRON)
	for side in [-1,1]:
		box(p+axis*(length*0.5-0.08)*side,thick*0.48+axis*0.17+Vector3.UP*sz.y,TRIM)
	if length<3.6:
		return
	var count=maxi(1,int(length/3.45))
	for j in count:
		var c=Vector3(p.x,2.43,p.z)+axis*length*((j+0.5)/count-0.5)
		box(c,axis*2.24+thick*0.38+Vector3.UP*1.44,IRON)
		box(c,axis*2.04+thick*0.4+Vector3.UP*1.23,["77c5df","ff9955","76ecd6","ffd390"][i],0.52 if j%3 else 0.24)
		for n in [-1,0,1]:
			box(c+axis*n*0.54,axis*0.046+thick*0.43+Vector3.UP*1.24,IRON)
		box(c+Vector3.UP*0.16,axis*2.1+thick*0.43+Vector3.UP*0.075,IRON)
		box(c-Vector3.UP*0.73,axis*2.36+thick*0.62+Vector3.UP*0.09,TRIM)

func _building(i:int):
	var v:Vector2=Harbor.WINGS[i]
	var center=Harbor.xyz(v*12)
	var tint=Harbor.TINTS[i]
	box(center+Vector3.UP*3.88,Vector3(15,0.23,15),IRON)
	box(center+Vector3.UP*4.09,Vector3(14.94,0.18,14.94),tint)
	box(center+Vector3.UP*5.38,Vector3(13.9,2.5,13.9),"344752")
	box(center+Vector3.UP*6.7,Vector3(14.58,0.28,14.58),IRON)
	box(center+Vector3.UP*7.6,Vector3(7,2,6.8),"24353b")
	for side in [true,false]:
		var axis=Vector3.RIGHT if side else Vector3.BACK
		var out=-v.y*Vector3.BACK if side else -v.x*Vector3.RIGHT
		var angle=atan2(out.x,out.z)
		for k in range(-3,4):
			var upper=center+Vector3.UP*5.42+axis*k*1.86+out*6.97
			box(upper,axis*1.54+out.abs()*0.08+Vector3.UP*1.54,IRON)
			if rng.randf()>0.4:
				box(upper+out*0.05,axis*1.4+out.abs()*0.07+Vector3.UP*1.4,"f39b50" if rng.randf()>0.46 else "66acc9",0.45)
			box(upper+out*0.14,axis*0.05+out.abs()*0.09+Vector3.UP*1.5,IRON)
			box(upper+out*0.14,axis*1.54+out.abs()*0.09+Vector3.UP*0.08,IRON)
		var plate=Harbor.xyz(v*(Vector2(10,5) if side else Vector2(5,13)),3.28)+out*0.29
		box(plate,axis*5.2+out.abs()*0.3+Vector3.UP*0.94,IRON)
		box(plate+out*0.17,axis*5.03+out.abs()*0.07+Vector3.UP*0.84,tint,0.25)
		sign_text(self, "%s   %s" % [char(65+i),Harbor.SIGNS[i]],plate+out*0.24+Vector3.UP*0.09,angle,0.46)
		sign_text(self, Harbor.EN_SIGNS[i],plate+out*0.24-Vector3.UP*0.27,angle,0.14,"f3f8db")
		var canopy=plate+out*0.22-Vector3.UP*0.71
		for k in range(-6,7):
			var color=tint if k%2==0 else "ddc49e"
			box(canopy+axis*k*0.36,axis*0.36+out.abs()*1.02+Vector3.UP*0.09,color)
			box(canopy+axis*k*0.36+out*0.48-Vector3.UP*0.085,axis*0.36+out.abs()*0.09+Vector3.UP*0.18,color)
		var vert=plate+axis*(-3.13 if side else 3.15)+out*0.37
		box(vert,Vector3(0.72,2.28,0.72),IRON)
		box(vert+Vector3.UP*0.02,Vector3(0.74,2.11,0.74),tint,0.45)
		var short_name=["冷\n库","机\n修","鱼\n市","候\n船"][i]
		sign_text(self,short_name,vert+out*0.39,angle,0.47)
		sign_text(self,short_name,vert+axis*0.39,atan2(axis.x,axis.z),0.47)
		sign_text(self,short_name,vert-axis*0.39,atan2(-axis.x,-axis.z),0.47)
		lantern(plate+out*0.84+axis*1.72-Vector3.UP*1.04,"ffad5c")
		lamp(self,canopy+out*0.45-Vector3.UP*0.64,"ffc477",1.7,4.9)
	for off in [Vector2(11.8,15.7),Vector2(12.8,8.3)]:
		var tube=Harbor.xyz(v*off,3.48)
		box(tube,Vector3(2.5,0.21,0.48),IRON)
		box(tube-Vector3.UP*0.14,Vector3(2.24,0.08,0.32),"aaf0ee",1.65)
		lamp(self,tube-Vector3.UP*0.34,"a3d6ed",1.18,5.1)
	for x in [-2,2]:
		var vent=center+Vector3(x,7.35,1.5)
		batch("tube",vent,Vector3(1,4.6,1),IRON)
		batch("shade",vent+Vector3.UP*2.3,Vector3(1.5,0.7,1.5),RUST)
	# Alternate boards at the open service lane.
	var exit_pos=Harbor.xyz(v*Vector2(19,10),3.3)
	box(exit_pos,Vector3(0.45,1.18,3.45),TRIM)
	for side in [-1,1]:
		sign_text(self,"侧门   SIDE",exit_pos+Vector3.RIGHT*0.25*side,side*PI/2,0.36,"94ebe4")

func lantern(p:Vector3,col:String):
	batch("egg",p,Vector3(0.42,0.51,0.42),col,2.35)
	batch("shade",p+Vector3.UP*0.28,Vector3(0.53,0.17,0.53),IRON)
	for h in [-0.24,0,0.18]:
		batch("tube",p+Vector3.UP*h,Vector3(0.44-absf(h)*0.51,0.032,0.44-absf(h)*0.51),RUST)
	rod(p-Vector3.UP*0.23,p-Vector3.UP*0.49,0.065,"d24925")
	glow(self,p,col,2.4,0.46)

func _crate(p:Vector3,sz:Vector3,cart:bool):
	var base=TRIM if cart else WOOD
	var trim="aba07a" if cart else "966845"
	box(p,sz,base)
	for h in [-1,0,1]:
		box(p+Vector3.UP*h*(sz.y*0.5-0.09),Vector3(sz.x+0.045,0.1,sz.z+0.045),trim)
	for x in [-1,1]:
		for z in [-1,1]:
			box(p+Vector3(x*(sz.x*0.5-0.048),0,z*(sz.z*0.5-0.048)),Vector3(0.15,sz.y+0.055,0.15),IRON)
		box(p+Vector3(0,sz.y*0.21,x*(sz.z*0.5+0.02)),Vector3(sz.x*0.34,0.19,0.04),"c6ac7d")
	if cart:
		box(p+Vector3.UP*(sz.y*0.5+0.12),Vector3(sz.x+0.31,0.24,sz.z+0.31),IRON)
		for k in [-1,1]:
			box(p+Vector3(k*0.25,1.19,0),Vector3(0.34,0.42,1.65),"9c4a30")
	else:
		for z in [-1,1]:
			box(p+Vector3(0,0,z*(sz.z*0.5+0.026)),Vector3(Vector2(sz.x,sz.y).length()*0.92,0.123,0.056),trim,0,Vector3(0,0,atan2(sz.y,sz.x)))

func _shelf(p:Vector3,sz:Vector3,wing:int):
	if sz.x<sz.z:
		box(p,sz,"415a5c")
		box(p+Vector3.UP*sz.y*0.5,Vector3(sz.x+0.1,0.12,sz.z+0.1),"90938c")
		for j in range(-1,2):
			box(p+Vector3(0,sz.y*0.7,j*0.92),Vector3(0.81,0.47,0.68),Harbor.TINTS[wing])
		return
	for x in [-1,1]:
		for z in [-1,1]:
			box(p+Vector3(x*2,0,z*0.66),Vector3(0.09,sz.y,0.09),IRON)
	for h in [0.2,0.88,1.56,2.24]:
		box(Vector3(p.x,h,p.z),Vector3(sz.x,0.095,sz.z),TRIM)
		if h>2:
			continue
		for j in range(-2,3):
			var mid=Vector3(p.x+j*0.75,h+0.32,p.z)
			var col=[WOOD,Harbor.TINTS[wing],RUST,"aa9268"][rng.randi()%4]
			if wing==1:
				batch("tube",mid,Vector3(0.66,0.53,0.66),col)
			else:
				box(mid,Vector3(0.71,0.55,1.16),col)
				box(mid,Vector3(0.11,0.56,1.18),"cabc8c")

func _rail(p:Vector3,sz:Vector3):
	var a=Vector3.RIGHT if sz.x>sz.z else Vector3.BACK
	box(p*Vector3(1,0,1)+Vector3.UP*0.29,Vector3(sz.x,0.58,sz.z),TRIM)
	rod(p-a*22+Vector3.UP*0.64,p+a*22+Vector3.UP*0.64,0.12,IRON)
	for n in range(-10,11):
		var q=p+a*n*2.15
		box(q,Vector3(0.1,1.48,0.1),IRON)
		if n%3==0:
			batch("tube",q+Vector3.UP*0.81,Vector3(0.15,0.15,0.15),AMBER,1)

func _clock(p:Vector3,sz:Vector3):
	box(p,sz,"48646a")
	var bottom=Vector3(p.x,0,p.z)
	for n in [-1,1]:
		for z in [-1,1]:
			box(bottom+Vector3(n*1.66,3,z*1.51),Vector3(0.29,6.12,0.29),IRON)
	for h in [0.2,2.4,3.6,5.9]:
		box(bottom+Vector3.UP*h,Vector3(3.9,0.22,3.58),IRON)
		box(bottom+Vector3.UP*(h+0.14),Vector3(3.84,0.045,3.54),"d38a3e",0.5)
	for j in 4:
		var out=Vector3.BACK.rotated(Vector3.UP,j*PI/2)
		var axis=out.cross(Vector3.UP)
		var c=bottom+out*(1.66 if j%2==0 else 1.8)+Vector3.UP*4.79
		var rot=Vector3(PI/2,j*PI/2,0)
		batch("tube",c,Vector3(1.97,0.16,1.97),IRON,0,rot)
		batch("tube",c+out*0.1,Vector3(1.68,0.1,1.68),"ffc77d",1.25,rot)
		for k in 12:
			var off=Vector3.UP.rotated(out,k*PI/6)
			rod(c+out*0.16+off*0.63,c+out*0.16+off*0.81,0.054,IRON)
		rod(c+out*0.2+axis*0.28-Vector3.UP*0.06,c+out*0.2-axis*0.6+Vector3.UP*0.13,0.088,IRON)
		rod(c+out*0.21,c+out*0.21+Vector3.UP*0.46+axis*0.1,0.084,IRON)
		box(c-Vector3.UP*1.78,Vector3(3.28,0.9,0.28), "712820",0.52,Vector3(0,j*PI/2,0))
		sign_text(self,"回  潮  渡  口",c+out*0.16-Vector3.UP*1.69,j*PI/2,0.4)
		sign_text(self,"F E R R Y    •    0 7",c+out*0.16-Vector3.UP*2.03,j*PI/2,0.145)
		if j>0:
			sign_text(self,"↓  供 电",c-Vector3.UP*3.36+out*0.05,j*PI/2,0.33,AQUA)
	batch("shade",bottom+Vector3.UP*6.55,Vector3(5.1,1.14,5.1),"28505a")
	batch("tube",bottom+Vector3.UP*7.83,Vector3(1.74,1.62,1.74),"ed6839",1.4)
	batch("spike",bottom+Vector3.UP*9.17,Vector3(3,1.53,3),IRON)
	rotor=pivot(self,bottom+Vector3.UP*7.84)
	for j in 8:
		var r=Vector3.BACK.rotated(Vector3.UP,j*PI/4)
		rod(bottom+Vector3.UP*7+r*0.97,bottom+Vector3.UP*8.55+r*0.97,0.095,IRON)
	clock_lamp=lamp(rotor,Vector3(0,0,1.1),"ff7037",3.5,6)
	glow(rotor,Vector3(0,0,1.13),"ff7242",5,0.7)
	var board=Harbor.xyz(Harbor.PANEL,1.25)
	box(board,Vector3(2.24,1.95,0.47),IRON)
	box(board+Vector3.BACK*0.26,Vector3(1.9,1.67,0.09),"41545b")
	sign_text(self,"总闸   /   POWER",board+Vector3(0,0.53,0.33),0,0.21,AQUA)
	for j in 3:
		var mid=board+Vector3((j-1)*0.54,-0.17,0.34)
		box(mid,Vector3(0.4,0.9,0.09),IRON)
		gauge.append(part(self,"box",mid+Vector3.BACK*0.06,Vector3(0.18,0.59,0.11),"ff672e",1.15))
	lamp(self,board+Vector3(0,0.65,1),"ffa65d",2.8,5.5)
	for x in [-1,1]:
		lantern(board+Vector3(x*1.54,0.68,0.12),"ff602b")

func _south():
	gate=pivot(self,Vector3(0,0,21.6))
	for j in range(-8,9):
		part(gate,"box",Vector3(j*0.285,1.43,0),Vector3(0.18,2.86,0.16),TRIM)
	for x in [-1,1]:
		box(Vector3(x*2.63,1.86,21.6),Vector3(0.4,3.72,0.6),IRON)
		lantern(Vector3(x*2.47,2.45,21.08),AQUA)
	box(Vector3(0,3.26,21.6),Vector3(5.65,0.92,0.45),"105548",0.3)
	sign_text(self,"南 闸     /     EXIT",Vector3(0,3.29,21.34),PI,0.52,AQUA)
	lamp(self,Vector3(0,2.84,20.9),"65ffe7",1.85,5)

func _skyline():
	for j in 4:
		var out=Vector3.BACK.rotated(Vector3.UP,j*PI/2)
		var axis=out.cross(Vector3.UP)
		for k in range(-5,6):
			var height=rng.randf_range(7,24)
			var p=out*rng.randf_range(30,40)+axis*(k*7.5)
			box(p+Vector3.UP*height*0.5,Vector3(7,height,7),"142432")
			for m in 5:
				box(p+Vector3.UP*(height-m*2.2-1.5)-out*3.52,Vector3(4.68,0.65,0.12),"65a5b7" if m%2 else AMBER,0.35,Vector3(0,j*PI/2,0))
		for dist in [6,16]:
			var anchor=out*dist+Vector3.UP*6.3
			for row in 2:
				var prev=anchor-axis*7+Vector3.UP*0.3*row
				for n in range(-6,8):
					var point=anchor+axis*n-Vector3.UP*(1.8-0.036*n*n-0.3*row)
					rod(prev,point,0.032,IRON)
					if row==0 and n%2==0:
						var tip=point-Vector3.UP*0.26
						rod(point,tip,0.024,IRON)
						batch("egg",tip,Vector3(0.14,0.21,0.14),AMBER,1.95)
						glow(self,tip,AMBER,0.93,0.42)
					prev=point
	# A dock crane behind each end of the waterway.
	for sign_x in [-1,1]:
		var foot=Vector3(sign_x*24,0,-7)
		for z in [-1,1]:
			rod(foot+Vector3(0,0,z*1.5),foot+Vector3.UP*12,0.64,IRON)
		rod(foot+Vector3.UP*11,foot+Vector3(-sign_x*7,15,1),0.61,IRON)
		rod(foot+Vector3(-sign_x*7,15,1),foot+Vector3(-sign_x*7,8.4,1),0.08,IRON)
		box(foot+Vector3.UP*11,Vector3(3,1.5,2.5),RUST)
		batch("egg",foot+Vector3.UP*12,Vector3(0.33,0.3,0.33),"ff3d27",2)

func _shutter(d:Dictionary):
	var root=pivot(self,Harbor.xyz(d.pos))
	root.rotation.y=0 if d.across else PI/2
	var door=pivot(root)
	shutters.append(door)
	part(door,"box",Vector3(0,1.365,0),Vector3(2.72,2.73,0.21),TRIM)
	for n in 14:
		part(door,"box",Vector3(0,0.1+n*0.19,0),Vector3(2.71,0.035,0.237),IRON)
	for side in [-1,1]:
		part(door,"box",Vector3(0,1.25,0.125*side),Vector3(0.82,0.43,0.08),IRON)
		sign_text(door,"▲   E   ▲",Vector3(0,1.25,0.18*side),0 if side==1 else PI,0.16)
		part(root,"box",Vector3(1.32*side,1.41,0),Vector3(0.12,2.82,0.37),IRON)
		part(root,"box",Vector3(1.32*side,1.31,0),Vector3(0.127,0.24,0.38),AQUA,1.0)
	part(root,"box",Vector3(0,3.23,0),Vector3(2.74,1.06,0.37),IRON)

func _beacon(j:int):
	var foot=Harbor.xyz(Harbor.SWITCHES[j])
	rod(foot,foot+Vector3.UP*3.9,0.132,IRON)
	batch("tube",foot+Vector3.UP*0.38,Vector3(0.4,0.76,0.4),IRON)
	for h in [0.25,0.65,1.95,3.1]:
		batch("tube",foot+Vector3.UP*h,Vector3(0.21 if h>1 else 0.42,0.115,0.21 if h>1 else 0.42),"faa231",0.45)
	batch("shade",foot+Vector3.UP*4.04,Vector3(1.28,0.47,1.28),IRON)
	box(foot+Vector3.UP*1.31,Vector3(0.46,0.64,0.47),IRON)
	var indicator=part(self,"box",foot+Vector3.UP*1.36,Vector3(0.5,0.28,0.5),AQUA,1.2)
	var bulb=part(self,"tube",foot+Vector3.UP*3.54,Vector3(0.57,0.63,0.57),"ffdc8d",3)
	var light=lamp(self,foot+Vector3.UP*3.25,"ffbf5b",8.6,7.4)
	var halo=glow(self,foot+Vector3.UP*3.52,"ffba53",5.4,0.8)
	var ring=pivot(self,foot)
	for k in 36:
		var angle=k*TAU/36.0
		var offset=Vector3(0,0.013,4.5).rotated(Vector3.UP,angle)
		if land.clear(Harbor.SWITCHES[j],Harbor.SWITCHES[j]+Vector2(offset.x,offset.z),[]):
			part(ring,"box",offset,Vector3(0.43,0.012,0.052),"ffb755",0.95,Vector3(0,angle,0))
	switches.append([light,halo,bulb,indicator,ring])

func prop(parent:Node3D,kind:String) -> Node3D:
	var mesh=pivot(parent)
	match kind:
		"glass":
			part(mesh,"tube",Vector3(0,0.14,0),Vector3(0.145,0.27,0.145),"358578",0.32)
			part(mesh,"shade",Vector3(0,0.291,0),Vector3(0.145,0.066,0.145),"358578",0.32)
			part(mesh,"tube",Vector3(0,0.364,0),Vector3(0.064,0.094,0.064),"439478",0.45)
			part(mesh,"tube",Vector3(0,0.418,0),Vector3(0.082,0.026,0.082),"73efb5",0.6)
			part(mesh,"tube",Vector3(0,0.17,0),Vector3(0.151,0.096,0.151),"fae2ad",0.4)
		"fuse":
			part(mesh,"tube",Vector3(0,0.255,0),Vector3(0.18,0.45,0.18),AMBER,1.75)
			for h in [0.08,0.43]:
				part(mesh,"tube",Vector3(0,h,0),Vector3(0.235,0.1,0.235),"b56b29",0.48)
			for h in [0.018,0.494]:
				part(mesh,"box",Vector3(0,h,0),Vector3(0.08,0.06,0.06),TRIM)
		"torch":
			part(mesh,"tube",Vector3(0,0.19,0),Vector3(0.12,0.38,0.12),IRON)
			part(mesh,"shade",Vector3(0,0.35,0),Vector3(0.23,0.16,0.23),TRIM,0,Vector3(PI,0,0))
			part(mesh,"tube",Vector3(0,0.44,0),Vector3(0.22,0.045,0.22),"b2e9ff",1.4)
		"cell":
			part(mesh,"box",Vector3(0,0.15,0),Vector3(0.23,0.29,0.155),"2e7382")
			part(mesh,"box",Vector3(0,0.19,0),Vector3(0.236,0.09,0.16),AQUA,0.9)
			for x in [-1,1]:
				part(mesh,"tube",Vector3(0.058*x,0.307,0),Vector3(0.046,0.05,0.046),TRIM)
	return mesh

func _add_item(item:Dictionary):
	var base=pivot(self,Harbor.xyz(item.pos))
	var color={"glass":"9cffe6","fuse":"ffab36","cell":"50dff7","torch":"c3caba"}[item.kind]
	var model=prop(base,item.kind)
	model.scale*=1.24
	glow(base,Vector3.UP*0.36,color,1.55 if item.kind=="fuse" else 0.89,0.28)
	part(base,"box",Vector3.UP*0.95,Vector3(0.12,0.12,0.02),color,1.3,Vector3(0,0,PI/4))
	if item.kind=="fuse":
		lamp(base,Vector3.UP*0.78,color,1.75,2.7)
		sign_text(base,"保险丝    FUSE",Vector3.UP*1.35,0,0.15,"ffca65",true)
	stock.append(base)

func animate(s,dt:float,t:float,ghost:bool):
	rotor.rotation.y=t*0.87
	env.fog_density=0.132 if ghost else (0.057+0.011*sin(t*0.21))
	env.fog_light_color=Color("182736" if ghost else "1b3647")
	for j in shutters.size():
		var door=shutters[j]
		door.position.y=move_toward(door.position.y,2.76 if s.opened[j] else 0.0,dt*10.5)
		door.visible=door.position.y<2.75
	for j in switches.size():
		var l=s.lamps[j]
		var a=switches[j]
		var on:bool=l.on>0 and (l.on>2 or sin(t*23)>-0.44)
		a[0].visible=on
		a[1].visible=on
		a[2].material_override=mat("ffdc8d",3) if on else mat("50443b")
		a[3].material_override=mat("f65a3c" if l.broken else ("ffb539" if l.cd>0 else AQUA),1.25)
		a[4].visible=on
	for j in s.items.size():
		var obj=s.items[j]
		if j==stock.size():
			_add_item(obj)
		var node=stock[j]
		node.visible=obj.live
		if obj.live:
			node.position=Harbor.xyz(obj.pos,0.09+0.034*sin(t*2.6+j))
			node.rotation.y=t*0.93+j
	for j in gauge.size():
		gauge[j].material_override=mat(AQUA if j<s.installed else "ff472c",1.2)
	gate.position.y=move_toward(gate.position.y,3.1 if s.installed>=s.NEEDED else 0.0,dt*2.4)

func _furniture(p:Vector3,sz:Vector3,kind:String,i:int):
	var axis=Vector3.RIGHT if sz.x>sz.z else Vector3.BACK
	var normal=Vector3.BACK if sz.x>sz.z else Vector3.RIGHT
	if kind=="divider":
		var width=maxf(sz.x,sz.z)
		box(p,sz,Harbor.TINTS[i])
		for h in [0.13,1.42,2.98,3.47]:
			box(Vector3(p.x,h,p.z),axis*width+normal*0.48+Vector3.UP*0.1,IRON)
		for side in [-1,1]:
			for k in range(0,int(width*2)):
				box(p+axis*(k*0.5-width*0.5+0.25),axis*0.058+normal*0.46+Vector3.UP*3.68,TRIM)
			var front=p+normal*0.28*side+Vector3.UP*0.36
			var normal_angle=atan2(normal.x*side,normal.z*side)
			box(front,axis*(width-0.45)+normal*0.09+Vector3.UP*1.0,IRON)
			sign_text(self,["冷 冻   /   −18°C","当 心 机 械","","末 班   23:48"][i],front+normal*0.064*side,normal_angle,minf(0.285,width*0.105))
			box(p+axis*(width*0.5-0.048)*side,axis*0.1+normal*0.51+Vector3.UP*3.69,IRON)
	elif kind=="bench":
		box(p-Vector3.UP*0.32,Vector3(3.86,0.135,0.23),IRON)
		for side in [-1,1]:
			box(p+Vector3(side*1.47,-0.48,0),Vector3(0.17,0.38,0.7),IRON)
		for j in 5:
			var base=p+Vector3((j-2)*0.82,-0.12,0)
			box(base,Vector3(0.76,0.17,0.77),"885022")
			box(base+Vector3(0,0.395,0.29),Vector3(0.76,0.78,0.16),"b47034",0,Vector3(0.1,0,0))
			box(base+Vector3(0.386,0.18,0.04),Vector3(0.06,0.09,0.74),IRON)
	else:
		box(p,sz,WOOD)
		box(p+Vector3.UP*0.58,Vector3(sz.x+0.06,0.19,sz.z+0.08),TRIM)
		for j in 6:
			var center=p+Vector3((j-2.5)*0.4,0.72,0)
			batch("egg",center,Vector3(0.259,0.21,0.75),"9abab9")
			batch("spike",center+Vector3(0,0,-0.35),Vector3(0.28,0.22,0.069),TRIM,0,Vector3(PI/2,0,0))
			batch("egg",center+Vector3(0.064,0.064,0.19),Vector3(0.044,0.04,0.048),IRON)
		lantern(p+Vector3(0,2.36,0),"ee7445")
		lamp(self,p+Vector3(0,1.95,0),"ff9e62",1.07,3.75)
