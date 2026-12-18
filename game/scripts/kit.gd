extends Node3D

# Shared primitives. Static architecture is batched by surface and shape.
var cache={}
var shapes={}
var batches={}
var font=SystemFont.new()
var glow_tex:GradientTexture2D

func _init():
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","DengXian","Arial"])
	font.font_weight=700
	var cube=BoxMesh.new()
	shapes.box=cube
	var tube=CylinderMesh.new()
	tube.top_radius=0.5
	tube.bottom_radius=0.5
	tube.height=1
	tube.radial_segments=12
	tube.rings=1
	shapes.tube=tube
	var sphere=SphereMesh.new()
	sphere.radial_segments=10
	sphere.rings=6
	shapes.egg=sphere
	var shade=CylinderMesh.new()
	shade.radial_segments=12
	shade.rings=1
	shade.top_radius=0.24
	shade.bottom_radius=0.5
	shade.height=1
	shapes.shade=shade
	var spike=CylinderMesh.new()
	spike.radial_segments=7
	spike.rings=1
	spike.top_radius=0.01
	spike.bottom_radius=0.5
	spike.height=1
	shapes.spike=spike
	glow_tex=GradientTexture2D.new()
	glow_tex.width=128
	glow_tex.height=128
	glow_tex.fill=GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from=Vector2(0.5,0.5)
	glow_tex.fill_to=Vector2(1,0.5)
	var grad=Gradient.new()
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.42),Color(1,1,1,0.1),Color(1,1,1,0)])
	grad.offsets=PackedFloat32Array([0,0.17,0.5,1])
	glow_tex.gradient=grad

func mat(code,em:float=0.0) -> Material:
	if code is Material:
		return code
	var key=str(code)+"/"+str(em)
	if not cache.has(key):
		var m=StandardMaterial3D.new()
		var c=Color(code)
		m.albedo_color=c
		m.roughness=0.7
		if em>0:
			m.emission_enabled=true
			m.emission=c
			m.emission_energy_multiplier=em
		if c.a<0.99:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		cache[key]=m
	return cache[key]

func part(parent:Node3D,shape:String,p:Vector3,size:Vector3,color,em:float=0.0,rot:Vector3=Vector3.ZERO) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=shapes[shape]
	node.material_override=mat(color,em)
	node.transform=Transform3D(Basis.from_euler(rot).scaled_local(size),p)
	if em>0:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func pivot(parent:Node3D,p:Vector3=Vector3.ZERO) -> Node3D:
	var node=Node3D.new()
	node.position=p
	parent.add_child(node)
	return node

func batch(shape:String,p:Vector3,size:Vector3,col,em:float=0.0,rot:Vector3=Vector3.ZERO):
	var m=mat(col,em)
	var key=shape+str(m.get_instance_id())
	if not batches.has(key):
		batches[key]=[shapes[shape],m,[],em>0]
	batches[key][2].append(Transform3D(Basis.from_euler(rot).scaled_local(size),p))

func box(p:Vector3,size:Vector3,color,em:float=0.0,rot:Vector3=Vector3.ZERO):
	batch("box",p,size,color,em,rot)

func rod(a:Vector3,b:Vector3,width:float,color,em:float=0):
	var d=b-a
	var angle=Quaternion(Vector3.UP,d.normalized()).get_euler()
	batch("tube",(a+b)*0.5,Vector3(width,d.length(),width),color,em,angle)

func flush():
	for entry in batches.values():
		var node=MultiMeshInstance3D.new()
		var group=MultiMesh.new()
		group.transform_format=MultiMesh.TRANSFORM_3D
		group.mesh=entry[0]
		group.instance_count=entry[2].size()
		for i in group.instance_count:
			group.set_instance_transform(i,entry[2][i])
		node.multimesh=group
		node.material_override=entry[1]
		if entry[3]:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	batches.clear()

func sign_text(parent:Node3D,txt:String,p:Vector3,angle:float,height:float,col:String="ffe1a3",billboard:bool=false) -> Label3D:
	var label=Label3D.new()
	label.font=font
	label.font_size=80
	label.pixel_size=height/80.0
	label.outline_size=3
	label.outline_modulate=Color(0.015,0.04,0.055,0.8)
	label.modulate=Color(col)
	label.text=txt
	label.position=p
	label.rotation.y=angle
	label.double_sided=false
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if billboard:
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label

func lamp(parent:Node3D,p:Vector3,col:String,energy:float,reach:float) -> OmniLight3D:
	var light=OmniLight3D.new()
	light.position=p
	light.light_color=Color(col)
	light.light_energy=energy
	light.omni_range=reach
	light.omni_attenuation=1.45
	light.distance_fade_enabled=true
	light.distance_fade_begin=20
	light.distance_fade_length=9
	parent.add_child(light)
	return light

func glow(parent:Node3D,p:Vector3,col:String,size:float,alpha:float=0.4) -> Sprite3D:
	var sprite=Sprite3D.new()
	sprite.texture=glow_tex
	sprite.modulate=Color(Color(col),alpha)
	sprite.pixel_size=size/128.0
	sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sprite.position=p
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISABLED
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test=false
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo=true
	m.albedo_texture=glow_tex
	m.disable_receive_shadows=true
	sprite.material_override=m
	parent.add_child(sprite)
	return sprite
