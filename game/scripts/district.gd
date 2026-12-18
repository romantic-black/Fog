extends "res://scripts/kit.gd"

const Harbor=preload("res://scripts/harbor.gd")
const Kit=preload("res://scripts/kit.gd")
const IRON="14242b"
const TRIM="374c50"
const WOOD="624336"
const RUST="754331"
const AMBER="ffae55"
const AQUA="67dec3"
const CEILING=3.85
var land
var env:Environment
var real:Node3D
var acoustic:Node3D
var shutters=[]
var switches=[]
var stock=[]
var gauge=[]
var exit_status:Label3D
var rng=RandomNumberGenerator.new()
var mortar=ShaderMaterial.new()
var vapour_mat=ShaderMaterial.new()
var quiet_mat=ShaderMaterial.new()
var structure=ShaderMaterial.new()

func build(world):
	land=world
	rng.seed=1707
	mortar.shader=preload("res://scripts/concrete.gdshader")
	structure.shader=preload("res://scripts/structure.gdshader")
	vapour_mat.shader=preload("res://scripts/vapour.gdshader")
	vapour_mat.set_shader_parameter("tint",Color("718e94"))
	quiet_mat.shader=preload("res://scripts/vapour.gdshader")
	quiet_mat.set_shader_parameter("tint",Color("6d8188"))
	quiet_mat.set_shader_parameter("density",0.29)
	_weather()
	var floor_mat=ShaderMaterial.new()
	floor_mat.shader=preload("res://scripts/quay.gdshader")
	box(Vector3(0,-0.1,0),Vector3(45,0.2,45),floor_mat)
	box(Vector3(0,3.97,0),Vector3(45,0.26,45),"242e31")
	for obj in land.solids:
		var p=Harbor.xyz(obj.pos,obj.h*0.5)
		var sz=Vector3(obj.size.x,obj.h,obj.size.y)
		match obj.kind:
			"wall","outer","divider":_wall(p,sz)
			"breaker":_board(p,sz)
			"pier":_pier(p,sz)
			"desk":_desk(p,sz)
			"cart","crate":_crate(p,sz,obj.kind=="cart")
			"rack","counter":_shelf(p,sz,obj.wing)
			"bench","stall":_furniture(p,sz,obj.kind,obj.wing)
	_pipes()
	_exit()
	for d in land.doors:
		_door(d)
	for j in Harbor.LIGHTS.size():
		_luminaire(j)
	for pt in Harbor.FAILED:
		_dead_light(pt)
	for j in Harbor.DUCTS.size():
		for side in 2:
			_grille(j,side)
	for item in land.loot:
		_add_item(item)
	flush()
	# Two separate visibility trees. The hunter never renders a survivor,
	# a lit hand, an item or cosmetic scenery in the architecture pass.
	var nodes=get_children()
	real=pivot(self)
	for node in nodes:
		if node is Node3D:
			node.reparent(real,false)
	acoustic=Kit.new()
	add_child(acoustic)
	acoustic.box(Vector3(0,-0.07,0),Vector3(44,0.14,44),structure)
	for o in land.solids:
		var h=minf(3.85,o.h)
		acoustic.box(Harbor.xyz(o.pos,h/2),Vector3(o.size.x,h,o.size.y),structure)
	for j in land.doors.size():
		var d=land.doors[j]
		var sz=Vector3(d.box.size.x,2.74,d.box.size.y)
		var sheet=part(acoustic,"box",Harbor.xyz(d.pos,1.37),sz,structure)
		shutters[j].append(sheet)
		var c=Harbor.xyz(d.pos,2.93)
		acoustic.box(c,Vector3(sz.x,0.23,sz.z),structure)
	for j in Harbor.DUCTS.size():
		var d=Harbor.DUCTS[j]
		if d[2]:
			for side in 2:
				var a=Harbor.xyz(d[side])
				acoustic.box(a+Vector3.UP*3.46,Vector3(1.65,0.36,1.65),structure)
				for sign_x in [-1,1]:
					for sign_z in [-1,1]:
						acoustic.box(a+Vector3(sign_x*0.73,0.02,sign_z*0.73),Vector3(0.15,0.024,0.15),"5aaebb",0.85)
				sign_text(acoustic,"↑  "+str(j-2),a+Vector3.UP*2.55,0,0.28,"70c5cb",true)
	acoustic.flush()
	acoustic.hide()

func _weather():
	var we=WorldEnvironment.new()
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("03090c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("7a97bb")
	env.ambient_light_energy=0.115
	env.fog_enabled=true
	env.fog_light_color=Color("0c1a21")
	env.fog_light_energy=0.48
	env.fog_density=0.115
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.95
	we.environment=env
	add_child(we)

func haze(parent:Node3D,at:Vector3,sz:Vector2,material:Material) -> MeshInstance3D:
	var sprite=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=sz
	sprite.position=at
	sprite.mesh=mesh
	sprite.material_override=material
	sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.extra_cull_margin=3.0
	parent.add_child(sprite)
	return sprite

func _wall(p:Vector3,sz:Vector3):
	var axis=Vector3.RIGHT if sz.x>sz.z else Vector3.BACK
	var normal=Vector3.BACK if sz.x>sz.z else Vector3.RIGHT
	var length=maxf(sz.x,sz.z)
	var depth=minf(sz.x,sz.z)
	box(p,sz,mortar)
	for h in [0.14,1.26,3.13]:
		box(Vector3(p.x,h,p.z),axis*length+normal*(depth+0.07)+Vector3.UP*(0.21 if h<1 else 0.065),IRON)
	for m in range(0,int(length),3):
		box(p+axis*(m-length/2+0.2),axis*0.084+normal*(depth+0.09)+Vector3.UP*sz.y,TRIM)
	if length>4.0:
		for side in [-1,1]:
			var face=normal*side
			var note=p+axis*0.63+face*(depth*0.5+0.032)
			box(note,axis*0.54+normal*0.016+Vector3.UP*0.74,"93866a")
			box(note+face*0.02+Vector3.UP*0.25,axis*0.43+normal*0.014+Vector3.UP*0.12,"643b2a")
			for j in 5:
				box(note+face*0.025+Vector3.UP*(0.067-0.071*j),axis*rng.randf_range(0.21,0.41)+normal*0.012+Vector3.UP*0.023,IRON)

func _pier(p:Vector3,sz:Vector3):
	box(p,sz,mortar)
	for h in [0.21,1.2,1.39,2.98]:
		box(Vector3(p.x,h,p.z),Vector3(sz.x+0.05,0.085,sz.z+0.05),RUST if h<1.5 else IRON)
	for side in [-1,1]:
		rod(p+Vector3(0,-1.87,side*0.45),p+Vector3(0,1.83,side*0.45),0.058,IRON)

func _desk(p:Vector3,sz:Vector3):
	var top=p+Vector3.UP*(sz.y*0.5)
	box(top-Vector3.UP*0.044,Vector3(sz.x,0.088,sz.z),"805b3d")
	box(top-Vector3.UP*0.14,Vector3(sz.x*0.96,0.12,sz.z*0.93),IRON)
	for x in [-1,1]:
		for z in [-1,1]:
			box(p+Vector3((sz.x*0.5-0.05)*x,-0.04,(sz.z*0.5-0.05)*z),Vector3(0.065,sz.y-0.08,0.065),TRIM)
	var offset=Vector3.RIGHT if sz.x>sz.z else Vector3.BACK
	var paper=top+offset*0.41
	box(paper+Vector3.UP*0.011,Vector3(0.27,0.019,0.33),"887954",0,Vector3(0,0.2,0))
	batch("tube",top-offset*0.43+Vector3.UP*0.074,Vector3(0.132,0.145,0.132),"acaaa1")
	batch("tube",top-offset*0.43+Vector3.UP*0.146,Vector3(0.115,0.005,0.115),IRON)

func _pipes():
	for row in range(-20,21,4):
		for h in [0,1]:
			var p=Vector3(row,3.52+h*0.16,0)
			var axis=Vector3.BACK
			if h:
				p=Vector3(0,3.62,row)
				axis=Vector3.RIGHT
			box(p,axis*44+Vector3.UP*0.32+axis.cross(Vector3.UP).abs()*0.25,"202d31")
	for x in [-19.7,-12.3,-2.5,-2.17,1.34,7,13.8,20.6]:
		var p=Vector3(x,3.26,0)
		rod(p-Vector3.BACK*22,p+Vector3.BACK*22,0.18,RUST if x<0 else TRIM)
		for z in range(-21,22,3):
			rod(p+Vector3.BACK*(z-0.067),p+Vector3.BACK*(z+0.067),0.246,IRON)
	for j in range(-4,5):
		var z=j*4.2
		for side in [-1,1]:
			var pt=Vector3(side*2.4,0.022,z)
			box(pt,Vector3(0.065,0.012,3.04),"9d7937")
			if j%2==0:
				for k in 6:
					box(pt+Vector3(0,0,k*0.26-0.7),Vector3(0.22,0.009,0.075),IRON,0,Vector3(0,0.56,0))
		var hook=Vector3(-2.1,3.29,z)
		for k in 8:
			var dx=k*0.51
			var y=2.8+0.036*(k-4)*(k-4)
			var q=Vector3(-2.1+dx,y,z+dx*0.11)
			rod(hook,q,0.027,IRON)
			hook=q
	for n in 66:
		var pt=Vector3(rng.randf_range(-20,20),rng.randf_range(0.08,0.92),rng.randf_range(-20,20))
		haze(self,pt,Vector2(4.7,1.65),quiet_mat)
	for side in [-1,1]:
		for v in [6.3,14.85]:
			var p=Vector3(0,2.58,v*side)
			box(p,Vector3(2.49,0.53,0.12),IRON)
			for x in [-1,1]:
				rod(p+Vector3(x,0.26,0),p+Vector3(x,1.23,0),0.024,TRIM)
			for z in [-1,1]:
				sign_text(self,"↑  总 配 电" if z*side>0 else ("南  闸  ↑" if side>0 else "北  廊  ↑"),p+Vector3(0,0,z*0.076),0 if z==1 else PI,0.255,"a1c7b8")
			lamp(self,p-Vector3.UP*0.51,"47878c",0.38,3.5)
	for j in 4:
		var v:Vector2=Harbor.WINGS[j]
		var p=Harbor.xyz(v*Vector2(11.9,18.2),1.84)
		sign_text(self,"配件柜   /   "+char(65+j),p,0 if v.y<0 else PI,0.19,"ccaa71")
		for x in [-1,1]:
			var pipe=Harbor.xyz(v*Vector2(12+x*1.59,18.61))
			rod(pipe,pipe+Vector3.UP*3.8,0.18,RUST)
			for h in [0.15,1.19,2.48,3.1]:
				batch("tube",pipe+Vector3.UP*h,Vector3(0.24,0.073,0.24),IRON)

func _door(d:Dictionary):
	var root=pivot(self,Harbor.xyz(d.pos))
	root.rotation.y=0 if d.across else PI/2
	var slide=pivot(root)
	shutters.append([slide])
	part(root,"box",Vector3(0,3.25,0),Vector3(2.86,1.2,0.39),IRON)
	for side in [-1,1]:
		part(root,"box",Vector3(side*1.32,1.35,0),Vector3(0.14,2.7,0.48),TRIM)
		part(root,"box",Vector3(side*1.32,1.41,0),Vector3(0.143,0.13,0.51),"6f9184",0.55)
		var plate=Vector3(0,2.96,0.235*side)
		var angle=0 if side>0 else PI
		part(root,"box",plate,Vector3(2.78,0.56,0.08),Harbor.TINTS[d.wing])
		sign_text(root,char(65+d.wing)+"   "+Harbor.SIGNS[d.wing],plate+Vector3(0,0.055,0.052*side),angle,0.25,"bec2ab")
		sign_text(root,Harbor.EN_SIGNS[d.wing],plate+Vector3(0,-0.169,0.052*side),angle,0.099,"b09e78")
		var panel=pivot(slide,Vector3(side*0.66,0,0))
		part(panel,"box",Vector3(0,1.35,0),Vector3(1.295,2.7,0.22),"374448")
		for h in [0.14,0.86,1.36,2.3,2.56]:
			part(panel,"box",Vector3(0,h,0),Vector3(1.22,0.066,0.256),IRON)
		for n in range(-2,3):
			part(panel,"box",Vector3(n*0.16,1.82,0),Vector3(0.09,0.53,0.25),IRON)
		part(panel,"box",Vector3(-side*0.46,1.23,0),Vector3(0.078,0.48,0.333),"ab823e",0.1)
	var small=Vector3(0,2.58,0.26)
	part(root,"box",small,Vector3(0.54,0.086,0.095),"daa554",0.57)
	glow(root,small,"e39544",1.28,0.22)
	lamp(root,Vector3(0,2.15,0),"659dac",0.32,4.2)

func _board(p:Vector3,sz:Vector3):
	box(p,sz,mortar)
	var front=Harbor.xyz(Harbor.PANEL,1.41)
	box(front,Vector3(2.48,2.65,0.49),IRON)
	box(front+Vector3.BACK*0.264,Vector3(2.18,2.34,0.048),TRIM)
	sign_text(self,"总 配 电   /   B2",front+Vector3(0,0.865,0.318),0,0.225,"dbc59d")
	for j in 3:
		var q=front+Vector3((j-1)*0.58,-0.06,0.326)
		box(q,Vector3(0.47,1.09,0.085),IRON)
		gauge.append(part(self,"tube",q+Vector3.BACK*0.14,Vector3(0.132,0.62,0.132),"c84932",0.9))
		for h in [-0.34,0.34]:
			box(q+Vector3(0,h,0.13),Vector3(0.24,0.12,0.23),"8c643a")
		rod(q-Vector3.UP*0.52,q-Vector3.UP*1.37,0.04,"714630")
	for side in [-1,1]:
		rod(front+Vector3(1.56*side,-1.4,0),front+Vector3(1.56*side,2.4,0),0.157,RUST)
		sign_text(self,"B2",Vector3(1.77*side,2.16,-0.52),PI/2*side,0.78,"997c59")
		lantern(front+Vector3(side*1.3,1.51,0.08),"f65128")
	lamp(self,front+Vector3(0,1.13,1.18),"fc7945",1.35,4.7)
	sign_text(self,"配 电 间",Vector3(0,2,-2.19),PI,0.36,"a58153")

func lantern(p:Vector3,col:String):
	batch("tube",p,Vector3(0.173,0.27,0.173),col,1.4)
	for h in [-0.14,0.14]:
		batch("tube",p+Vector3.UP*h,Vector3(0.237,0.054,0.237),IRON)
	for side in [-1,1]:
		box(p+Vector3.RIGHT*0.073*side,Vector3(0.018,0.27,0.22),IRON)
	glow(self,p,col,1.7,0.45)

func _exit():
	var c=Vector3(0,1.42,21.82)
	for n in [-1,1]:
		box(c+Vector3.RIGHT*0.74*n,Vector3(1.45,2.84,0.3),TRIM)
		box(c+Vector3(0.19*n,0,-0.19),Vector3(0.12,0.67,0.17),"ad784d")
		box(c+Vector3(0.78*n,0.42,-0.17),Vector3(0.61,0.54,0.07),IRON)
	box(c+Vector3.UP*1.68,Vector3(3.25,0.49,0.35),IRON)
	exit_status=sign_text(self,"南闸   /   停电",c+Vector3(0,1.68,-0.195),PI,0.281,"d47050")
	lamp(self,c+Vector3(0,0.91,-1.1),"6ea29a",0.84,4.28)

func _dead_light(pt:Vector2):
	var at=Harbor.xyz(pt,3.13)
	box(at,Vector3(1.96,0.17,0.49),IRON)
	for x in [-0.71,0.71]:
		rod(at+Vector3.RIGHT*x,at+Vector3.RIGHT*x+Vector3.UP*0.72,0.017,TRIM)
	for z in [-1,1]:
		rod(at+Vector3(-0.81,-0.14,z*0.12),at+Vector3(0.81,-0.14,z*0.12),0.073,"716e5f")
	rod(at+Vector3(0.8,0.01,0.03),at+Vector3(0.96,-0.43,0.14),0.024,IRON)

func _luminaire(j:int):
	var at=Harbor.xyz(Harbor.LIGHTS[j],3.18)
	_dead_light(Harbor.LIGHTS[j])
	var tubes=part(self,"box",at-Vector3.UP*0.23,Vector3(1.77,0.07,0.38),"ffe4b5",2.7)
	var halo=glow(self,at-Vector3.UP*0.26,"ffbe64",4.2,0.67)
	var beam=SpotLight3D.new()
	beam.position=at-Vector3.UP*0.28
	beam.rotation.x=-PI/2
	beam.light_color=Color("ffcd8b")
	beam.light_energy=12.0
	beam.spot_range=6.7
	beam.spot_angle=55
	beam.spot_angle_attenuation=0.36
	beam.shadow_enabled=true
	beam.light_cull_mask=1
	beam.spot_attenuation=0.95
	add_child(beam)
	var pt=Harbor.xyz(Harbor.SWITCHES[j],1.34)
	if j in [2,3]:
		rod(pt-Vector3.UP*1.34,pt+Vector3.UP*0.18,0.096,IRON)
		batch("tube",pt-Vector3.UP*1.29,Vector3(0.28,0.12,0.28),IRON)
	box(pt,Vector3(0.34,0.49,0.34),IRON)
	var led=part(self,"box",pt+Vector3.UP*0.02,Vector3(0.363,0.142,0.363),AQUA,1.0)
	var sp=glow(self,pt,AQUA,1.05,0.37)
	var safe=pivot(self)
	for i in 52:
		var a=TAU*i/52.0
		var d=Vector2(cos(a),sin(a))
		var edge:Vector2=Harbor.LIGHTS[j]+d*3.9
		if land.clear(Harbor.LIGHTS[j],edge,[]):
			part(safe,"box",Harbor.xyz(edge,0.021),Vector3(0.024,0.018,0.19),"e29a55",0.53,Vector3(0,-a,0))
	switches.append([beam,tubes,halo,led,sp,safe])

func _grille(j:int,side:int):
	var d=Harbor.DUCTS[j]
	var pt=Harbor.xyz(d[side],3.56 if d[2] else 0.036)
	box(pt,Vector3(1.48,0.064,1.48),TRIM)
	box(pt+Vector3.UP*(0.043 if not d[2] else -0.043),Vector3(1.3,0.048,1.3),"060d11")
	for k in range(-5,6):
		box(pt+Vector3(k*0.111,0,0),Vector3(0.048,0.15,1.22),TRIM)
	if not d[2]:
		for x in [-1,1]:
			box(pt+Vector3(x*0.68,0.043,0),Vector3(0.056,0.016,1.23),"7c998a",0.32)
		for k in 3:
			box(pt+Vector3((k-1)*0.21,0.068,0.65),Vector3(0.14,0.019,0.075),AMBER,0.47)
	else:
		box(pt+Vector3.UP*0.112,Vector3(1.72,0.21,1.72),IRON)
		haze(self,pt-Vector3.UP*0.31,Vector2(2.82,1.15),quiet_mat)

func prop(parent:Node3D,kind:String) -> Node3D:
	var model=pivot(parent)
	if kind=="glass":
		var glass=mat("356853db",0.09)
		part(model,"tube",Vector3(0,0.146,0),Vector3(0.144,0.27,0.144),glass)
		part(model,"tube",Vector3(0,0.014,0),Vector3(0.147,0.028,0.147),"164830")
		part(model,"shade",Vector3(0,0.31,0),Vector3(0.145,0.076,0.145),glass)
		part(model,"tube",Vector3(0,0.394,0),Vector3(0.066,0.105,0.066),glass)
		part(model,"tube",Vector3(0,0.45,0),Vector3(0.082,0.024,0.082),"75ad8d",0.14)
		part(model,"tube",Vector3(0,0.464,0),Vector3(0.055,0.006,0.055),"050c08")
		part(model,"tube",Vector3(0,0.175,0),Vector3(0.15,0.132,0.15),"efe2b5",0.085)
		for h in [0.121,0.23]:
			part(model,"tube",Vector3(0,h,0),Vector3(0.153,0.014,0.153),"923d21")
		for side in [-1,1]:
			part(model,"egg",Vector3(0,0.176,0.075*side),Vector3(0.065,0.072,0.009),"923d21")
	else:
		part(model,"tube",Vector3(0,0.21,0),Vector3(0.139,0.412,0.139),"d5b172",0.43)
		for h in [0.061,0.362]:
			part(model,"tube",Vector3(0,h,0),Vector3(0.189,0.114,0.189),"87552c")
		part(model,"tube",Vector3(0,0.21,0),Vector3(0.15,0.043,0.15),AMBER,1.2)
	return model

func _add_item(item:Dictionary):
	var n=pivot(self)
	prop(n,item.kind)
	if item.kind=="fuse":
		glow(n,Vector3.UP*0.24,AMBER,1.07,0.28)
		lamp(n,Vector3.UP*0.47,"eaaa54",0.62,1.89)
	stock.append(n)

func animate(s,dt:float,t:float,ghost:bool):
	real.visible=not ghost
	acoustic.visible=ghost
	env.fog_density=0.119+0.014*sin(t*0.21)
	for j in shutters.size():
		var nodes=shutters[j]
		var width=move_toward(nodes[0].scale.x,0.015 if s.opened[j] else 1.0,dt*2.94)
		nodes[0].scale.x=width
		nodes[0].visible=width>0.02
		nodes[1].visible=not s.opened[j]
	for j in switches.size():
		var l=s.lamps[j]
		var a=switches[j]
		var on:bool=l.on>0.0
		for k in [0,1,2,5]:
			a[k].visible=on
		a[0].light_energy=10.7+(0.57 if l.on>3 else 3.9)*sin(t*28.32)+0.45*sin(t*47)
		a[3].material_override=mat("a54a32" if l.cd>0 else (AMBER if on else AQUA),1.0)
		a[4].visible=l.cd<=0
	for j in s.items.size():
		var obj=s.items[j]
		stock[j].visible=obj.live
		stock[j].position=Harbor.xyz(obj.mesh,obj.h+0.006)
	for j in gauge.size():
		gauge[j].material_override=mat(AQUA if j<s.installed else "c64021",1.13)
	exit_status.text="南闸   /   出口" if s.installed>=3 else "南闸   /   停电"
	exit_status.modulate=Color(AQUA if s.installed>=3 else "d47050")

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

func _furniture(p:Vector3,sz:Vector3,kind:String,i:int):
	var axis=Vector3.RIGHT if sz.x>sz.z else Vector3.BACK
	var normal=Vector3.BACK if sz.x>sz.z else Vector3.RIGHT
	if kind=="bench":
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
