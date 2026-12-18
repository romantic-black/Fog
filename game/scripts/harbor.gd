extends RefCounted

# All gameplay is on a horizontal plane. Vector2.y corresponds to world Z.
# The drawing, navigation, collisions and map share these measurements in metres.
const SIZE = 22.0
const RADIUS = 0.34
const PANEL = Vector2(0, 1.25)
const EXIT = Vector2(0, 21.1)
const NEST = Vector2(0, -17)
const WINGS = [Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]
const SIGNS = ["冷  藏  库", "机  修  厂", "鱼  市  场", "候  船  厅"]
const EN_SIGNS = ["COLD STORE", "WORKSHOP", "FISH MARKET", "WAITING HALL"]
const TINTS = ["368aaa", "d85637", "28917c", "cc8936"]
const SWITCHES = [Vector2(-3.55,-8),Vector2(3.55,-8),Vector2(-3.55,8),Vector2(3.55,8),
	Vector2(-3, -1.5),Vector2(2.8, 18.8)]
const ROUTE = [Vector2(0,-15), Vector2(8,-3), Vector2(15,-3), Vector2(3,3),
	Vector2(0,15), Vector2(-10,3), Vector2(-15,-3),Vector2(-3,-4)]
var blocks: Array[Rect2] = []
var solids: Array = []
var doors: Array = []
var loot: Array = []
var nav = AStarGrid2D.new()
var nearby: Dictionary = {}

func _init():
	for sign_x in [-1,1]:
		_add("rail", Vector2(22.25*sign_x,0),Vector2(0.5,45),1.5)
		_add("rail", Vector2(0,22.25*sign_x),Vector2(44,0.5),1.5)
	_add("tower",Vector2(0,-0.55),Vector2(3.5,3.2),6)
	for i in 4:
		var v: Vector2 = WINGS[i]
		# Two noisy shutters and one permanently open side passage per wing.
		_add("wall",v*Vector2(12,19),Vector2(14.3,0.32),3.85,i)
		_split(v, 5, 10, true, true, i)
		_split(v, 5, 13, false, true, i)
		_split(v, 19, 10, false, false, i)
		_add("rack",v*Vector2(11,11.9),Vector2(4.3,1.45),2.25,i)
		_add("counter",v*Vector2(15.5,15),Vector2(1.4,4),1.24,i)
		_add("crate",v*Vector2(7.1,8.2),Vector2(1.85,1.75),1.7,i)
		_add("crate",v*Vector2(16.7,6.3),Vector2(2.1,1.9),1.12,i)
		_add("crate",v*Vector2(7.3,16.6),Vector2(2.2,2.1),1.08,i)
		_add("crate",v*Vector2(12.8,3.9),Vector2(2.65,1.5),1.85,i)
		_add("cart",v*Vector2(2.9,11),Vector2(1.95,2.5),1.95,i)
		_pickup("fuse", v*Vector2(11.8,16))
		_pickup("cell", v*Vector2(15,9))
		_pickup("glass",v*Vector2(10.2,7.1))
		_pickup("glass",v*Vector2(7.1,13.4))
		_pickup("glass",v*Vector2(8,3))
	# Irregular cover breaks the line of sight differently in each building.
	_add("divider",Vector2(-14.4,-8.3),Vector2(0.42,6.5),3.74,0)
	_add("divider",Vector2(-9.35,-16.4),Vector2(0.42,5.2),3.74,0)
	_add("crate",Vector2(-16.9,-12.3),Vector2(1.85,1.16),1.44,0)
	_add("divider",Vector2(12.8,-7.15),Vector2(0.42,4.2),3.74,1)
	_add("divider",Vector2(7.3,-14.65),Vector2(4.6,0.42),3.74,1)
	_add("divider",Vector2(17.8,-12.35),Vector2(2.4,0.42),3.74,1)
	_add("stall",Vector2(-16.05,10.93),Vector2(3.15,1.15),1.26,2)
	_add("stall",Vector2(-9.8,14.15),Vector2(2.7,1.1),1.26,2)
	_add("bench",Vector2(13,8.12),Vector2(4.2,0.83),1.34,3)
	_add("bench",Vector2(9.75,14.01),Vector2(4.2,0.83),1.34,3)
	_add("divider",Vector2(14.0,16.8),Vector2(0.37,4.4),3.74,3)
	for x in [-1,1]:
		_add("crate", Vector2(x*3.35,-16.4),Vector2(2.45,2.1),1.85)
		_add("crate", Vector2(x*3.8,15.4),Vector2(1.65,2.75),1.18)
		_add("crate", Vector2(17.8*x,1),Vector2(1.7,3.5),2.1)
		_pickup("cell",Vector2(2.2*x,4.5))
		_pickup("glass",Vector2(1.3*x,15.4))
		_pickup("torch",Vector2(5.9*x,20.3))
	_pickup("glass",Vector2(0,-9))
	_build_navigation()

func _split(v: Vector2, fixed: float, centre: float, across: bool, shutter: bool, i:int):
	var gap = 1.36 if shutter else 1.7
	for ends in [Vector2(5,centre-gap),Vector2(centre+gap,19)]:
		var mid: float = (ends.x+ends.y)*0.5
		var length: float = ends.y-ends.x
		var p = Vector2(mid,fixed) if across else Vector2(fixed,mid)
		var s = Vector2(length,0.32) if across else Vector2(0.32,length)
		_add("wall",v*p,s,3.85,i)
	if shutter:
		var pos = v*(Vector2(centre,fixed) if across else Vector2(fixed,centre))
		var sz = Vector2(2*gap,0.25) if across else Vector2(0.25,2*gap)
		doors.append({"pos":pos, "box":Rect2(pos-sz/2,sz), "across":across,"wing":i})

func _add(kind:String, p:Vector2, size:Vector2, h:float, wing:int=-1):
	var rect = Rect2(p-size/2,size)
	blocks.append(rect)
	solids.append({"kind":kind,"pos":p,"size":size,"h":h,"wing":wing})
	var lo = Vector2i((rect.position-Vector2.ONE).floor())
	var hi = Vector2i((rect.end+Vector2.ONE).ceil())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var cell = Vector2i(x,y)
			if not nearby.has(cell):
				nearby[cell] = []
			nearby[cell].append(rect)

func _pickup(kind:String, p:Vector2):
	loot.append({"kind":kind,"pos":p,"live":true,"charge":100.0})

func _build_navigation():
	nav.region = Rect2i(-43,-43,87,87)
	nav.cell_size = Vector2(0.5,0.5)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for x in range(-43,44):
		for y in range(-43,44):
			var id = Vector2i(x,y)
			if blocked(Vector2(id)*0.5, [], RADIUS+0.07):
				nav.set_point_solid(id)

func _nearest(p:Vector2) -> Vector2i:
	var base = Vector2i((p*2).round()).clamp(Vector2i(-43,-43),Vector2i(43,43))
	if not nav.is_point_solid(base):
		return base
	for step in [1,2,3]:
		for slope in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]:
			var id:Vector2i = base + slope*step
			if nav.is_in_boundsv(id) and not nav.is_point_solid(id):
				return id
	return base

func route(a:Vector2, b:Vector2) -> PackedVector2Array:
	# Bots can operate doors so a closed shutter stays traversable in this graph.
	return nav.get_point_path(_nearest(a),_nearest(b))

func blocked(p:Vector2, opened:Array, radius:float=RADIUS) -> bool:
	if absf(p.x) > SIZE-radius or absf(p.y) > SIZE-radius:
		return true
	for rect: Rect2 in nearby.get(Vector2i(p.floor()),[]):
		if rect.grow(radius).has_point(p):
			return true
	for i in opened.size():
		if not opened[i] and doors[i].box.grow(radius).has_point(p):
			return true
	return false

func slide(p:Vector2, d:Vector2, opened:Array) -> Vector2:
	var n = maxi(1,ceili(d.length()/0.2))
	d /= n
	for step in n:
		if not blocked(p+Vector2(d.x,0), opened):
			p.x += d.x
		if not blocked(p+Vector2(0,d.y), opened):
			p.y += d.y
	return p

static func crosses(a:Vector2, b:Vector2, rect:Rect2) -> bool:
	var end = rect.end
	if maxf(a.x,b.x)<rect.position.x or minf(a.x,b.x)>end.x or maxf(a.y,b.y)<rect.position.y or minf(a.y,b.y)>end.y:
		return false
	# A line intersects a rectangle if their projections overlap on all three axes.
	var norm = (b-a).orthogonal()
	return absf((a-rect.get_center()).dot(norm))*2.0 <= norm.abs().dot(rect.size)

func clear(a:Vector2, b:Vector2, opened:Array, ignore:int=-1, margin:float=0.0) -> bool:
	for rect in blocks:
		if crosses(a,b,rect.grow(margin)):
			return false
	for i in opened.size():
		if i!=ignore and not opened[i] and crosses(a,b,doors[i].box.grow(margin)):
			return false
	return true

static func inside(p:Vector2) -> bool:
	return minf(absf(p.x),absf(p.y))>5 and maxf(absf(p.x),absf(p.y))<19

static func forward(yaw:float) -> Vector2:
	return Vector2(-sin(yaw),-cos(yaw))

static func yaw_to(d:Vector2) -> float:
	return atan2(-d.x,-d.y)

static func xyz(p:Vector2, h:float=0.0) -> Vector3:
	return Vector3(p.x,h,p.y)
