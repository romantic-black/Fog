extends RefCounted

const Harbor = preload("res://scripts/harbor.gd")
const Brains = preload("res://scripts/brains.gd")
const RUN = 1
const SNEAK = 2
const USE = 1
const FLASH = 2
const THROW = 3
const STRIKE = 4
const DASH = 5
const KNOCK = 6
const DROP = 7
const NEEDED = 3
const ROUND_TIME = 300.0
const LAMP_R = 4.55
const REACH = 2.55
const SPAWNS = [Vector2(0,17.45),Vector2(-1.8,18.6),Vector2(1.8,18.6),Vector2(-0.95,16.7)]
const HUNTER = 0
var land
var brains
var players: Array = []
var items: Array = []
var opened: Array = []
var locks: Array = []
var lamps: Array = []
var shots: Array = []
var events: Array = []
var time = 0.0
var installed = 0
var result = ""
var practice = false
var shot_id = 0
var scores = {"revives":0, "breaks":0, "throws":0, "banish":0, "hits":0}
var tick = 0

func _init(world):
	land = world
	brains = Brains.new()

func start(owners:Array, safe:bool=false):
	practice = safe
	players.clear()
	shots.clear()
	events.clear()
	lamps.clear()
	installed = 0
	result = ""
	tick = 0
	time = 0
	shot_id = 0
	for k in scores:
		scores[k]=0
	items = land.loot.duplicate(true)
	opened.resize(land.doors.size())
	opened.fill(false)
	locks.resize(opened.size())
	locks.fill(0.0)
	for j in Harbor.SWITCHES.size():
		lamps.append({"on":9.0 if j==5 else 0.0,"cd":0.0,"broken":false})
	for i in owners.size():
		var ghost = i==0
		var p = {
			"id":i,"owner":owners[i],"pos":Harbor.NEST if ghost else SPAWNS[i-1],
			"yaw":PI if ghost else 0.0,"pitch":0.0,"move":Vector2.ZERO,"keys":0,
			"hp":100.0,"inv":0.0,"cd":0.0,"dash":0.0,"burst":0.0,"stun":0.0,
			"energy":100.0,"lit":not ghost,"torch":not ghost,"fuse":false,"glass":0,
			"step":0.0,"speed":0.0,"burn":0.0,"talk":0.0,"voice_cd":0.0,
			"stamina":100.0,"winded":false,
			"swing":0.0,"knock":0.0,"slow":0.0,"rescues":0,"delivered":0
		}
		players.append(p)
	brains.reset(players.size())

func set_input(i:int, axis:Vector2, yaw:float, pitch:float, keys:int):
	if i<0 or i>=players.size() or not axis.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var p = players[i]
	p.move=axis.limit_length()
	p.yaw=wrapf(yaw,-PI,PI)
	p.pitch=clampf(pitch,-1.31,1.31)
	p.keys=keys&3

func event(kind:String, pos:Vector2, source:int=-1, volume:float=0, note:String=""):
	events.append([kind,pos,source,volume,note])
	if source != 0 and volume > 0 and players[0].owner==0:
		brains.hear(self,pos,volume,kind)

func can_talk(i:int) -> bool:
	return i>=0 and i<players.size() and players[i].stun<=0 and result.is_empty()

func speak(i:int):
	if not can_talk(i):
		return
	var p = players[i]
	p.talk=0.24
	if p.voice_cd<=0:
		p.voice_cd=0.4
		if i!=0 and players[0].owner==0:
			brains.hear(self,p.pos,12.0,"talk")

func earshot(sender:int, listener:int) -> float:
	var a:Vector2=players[sender].pos
	var b:Vector2=players[listener].pos
	var clear_path = land.clear(a,b,opened)
	var dist = (15.0 if listener==0 else 10.0)*(1.0 if clear_path else 0.58)
	return clampf(1.0-a.distance_to(b)/dist,0,1)*(1.0 if clear_path else 0.55)

# Closest usable object within a directional cone. Doors are targeted through
# their opening, even after the shutter has rolled up.
func target(i:int) -> Dictionary:
	if i<0 or i>=players.size():
		return {}
	var p = players[i]
	if p.hp<=0 or p.stun>0:
		return {}
	var best = {"score":99.0}
	if i!=0:
		for q in players:
			if q.id!=0 and q.hp<=0:
				_offer(best,p,"rescue",q.id,q.pos,-1,1.0)
		if installed<NEEDED:
			_offer(best,p,"panel",0,Harbor.PANEL)
		_offer(best,p,"exit",0,Harbor.EXIT)
		for j in items.size():
			var item = items[j]
			if item.live and item.pos.distance_squared_to(p.pos)<REACH*REACH:
				_offer(best,p,item.kind,j,item.pos)
	for j in Harbor.SWITCHES.size():
		_offer(best,p,"lamp",j,Harbor.SWITCHES[j])
	for j in land.doors.size():
		var d=land.doors[j]
		var pt:Vector2=d.pos
		if d.across:
			pt.x+=clampf(p.pos.x-pt.x,-1,1)
		else:
			pt.y+=clampf(p.pos.y-pt.y,-1,1)
		_offer(best,p,"door",j,pt,j)
	return best if best.has("kind") else {}

func _offer(best:Dictionary,p:Dictionary,kind:String,j:int,pos:Vector2,ignore:int=-1,bonus:float=0):
	var d:Vector2=pos-p.pos
	var dist=d.length()
	if dist>REACH:
		return
	var facing=d.normalized().dot(Harbor.forward(p.yaw))
	if facing<0.49 and dist>0.92:
		return
	var score=dist+1.55*(1.0-facing)-bonus
	if score<best.score and land.clear(p.pos,pos,opened,ignore):
		best.merge({"score":score,"kind":kind,"index":j,"pos":pos},true)

func act(i:int, action:int):
	if i<0 or i>=players.size() or result!="" or (practice and i==0):
		return
	var p=players[i]
	if p.hp<=0 or p.stun>0:
		return
	match action:
		USE:
			var obj=target(i)
			if not obj.is_empty():
				use(p,obj.kind,obj.index)
		FLASH:
			if i>0 and p.torch and p.energy>0 and p.slow<=0:
				p.lit=not p.lit
				p.slow=0.25
				event("click",p.pos,i,6)
		THROW:
			if i>0 and p.glass>0 and p.cd<=0:
				p.glass-=1
				p.cd=0.6
				p.swing=0.4
				shot_id+=1
				var angle=clampf(p.pitch+0.22,-0.85,1.25)
				var v=Harbor.forward(p.yaw)*13.0*cos(angle)
				shots.append({"id":shot_id, "pos":p.pos, "height":1.43, "v":v, "vy":13.0*sin(angle),"owner":i})
				event("toss",p.pos,i,3)
				scores.throws+=1
		STRIKE:
			if i==0 and p.cd<=0:
				_strike(p)
		DASH:
			if i==0 and p.dash<=0:
				p.dash=6.0
				p.burst=0.34
				event("shriek",p.pos,0,16)
		KNOCK:
			if p.knock<=0:
				event("knock",p.pos,i,22)
				p.knock=2.5
		DROP:
			if i==0 or p.slow>0:
				return
			if p.fuse:
				_drop(p,"fuse")
			elif p.torch:
				_drop(p,"torch")
			p.slow=0.32

func _drop(p:Dictionary, kind:String):
	var point=land.slide(p.pos,Harbor.forward(p.yaw)*1.15,opened)
	var obj={"kind":kind,"pos":point,"live":true,"charge":p.energy}
	if kind=="fuse":
		p.fuse=false
	else:
		p.torch=false
		p.lit=false
	for j in items.size():
		if items[j].kind==kind and not items[j].live:
			items[j]=obj
			event("pickup",point,p.id,6)
			return
	items.append(obj)
	event("pickup",point,p.id,6)

func use(p:Dictionary,kind:String,j:int):
	var i:int=p.id
	if p.hp<=0 or p.stun>0 or result!="":
		return
	var point:Vector2
	match kind:
		"door":
			var d=land.doors[j]
			if locks[j]>0 or d.pos.distance_to(p.pos)>3.8 or not land.clear(p.pos,d.pos,opened,j):
				return
			if opened[j]:
				for q in players:
					if d.box.grow(Harbor.RADIUS+0.06).has_point(q.pos):
						event("note",p.pos,i,0,"blocked")
						return
				for obj in items:
					if obj.live and d.box.grow(0.35).has_point(obj.pos):
						event("note",p.pos,i,0,"blocked")
						return
			opened[j]=not opened[j]
			locks[j]=0.55
			event("door",d.pos,i,20)
			return
		"lamp":
			point=Harbor.SWITCHES[j]
		"panel":
			point=Harbor.PANEL
		"exit":
			point=Harbor.EXIT
		"rescue":
			point=players[j].pos
		_:
			point=items[j].pos
	if point.distance_to(p.pos)>REACH or not land.clear(p.pos,point,opened):
		return
	if kind=="lamp":
		var l=lamps[j]
		if i==0:
			if not l.broken and p.cd<=0:
				l.on=0.0
				l.cd=32.0
				l.broken=true
				p.cd=1.15
				p.swing=0.46
				event("smash",point,i,23)
				scores.breaks+=1
		elif l.cd<=0:
			l.on=0.0 if l.on>0 else 14.0
			if l.on<=0:
				l.cd=17.0
			event("switch",point,i,16)
		return
	if i==0:
		return
	match kind:
		"panel":
			if p.fuse and installed<NEEDED:
				p.fuse=false
				installed+=1
				p.delivered+=1
				event("relay",point,i,27,"gate" if installed==NEEDED else "power")
		"exit":
			if installed>=NEEDED:
				finish("escape")
		"rescue":
			var q=players[j]
			if q.hp<=0 and j!=0:
				q.hp=50.0
				q.inv=4
				q.lit=q.torch and q.energy>0
				p.rescues+=1
				scores.revives+=1
				event("rescue",point,i,12,"saved")
		_:
			var obj=items[j]
			if not obj.live or obj.kind!=kind:
				return
			match kind:
				"fuse":
					if p.fuse or installed>=NEEDED:
						return
					p.fuse=true
				"glass":
					if p.glass>=3:
						return
					p.glass+=1
				"cell":
					if not p.torch or p.energy>=98:
						return
					p.energy=minf(100,p.energy+65)
				"torch":
					if p.torch:
						return
					p.torch=true
					p.energy=obj.charge
					p.lit=p.energy>0
				_:
					return
			obj.live=false
			event("pickup",point,i,8,kind)

func _strike(p:Dictionary):
	p.cd=1.85 if p.owner==0 else 1.16
	p.swing=0.46
	var victim=null
	var best=2.4
	var dir=Harbor.forward(p.yaw)
	for q in players:
		if q.id==0 or q.hp<=0 or q.inv>0:
			continue
		var d:Vector2=q.pos-p.pos
		if d.length()<best and (d.length()<0.7 or d.normalized().dot(dir)>0.45) and land.clear(p.pos,q.pos,opened):
			victim=q
			best=d.length()
	if victim==null:
		event("miss",p.pos,0,10)
		return
	victim.hp-=50
	victim.inv=2.25
	scores.hits+=1
	if victim.hp<=0:
		victim.lit=false
		victim.speed=0.0
		if victim.fuse:
			_drop(victim,"fuse")
	event("hit",victim.pos,victim.id,16,"down" if victim.hp<=0 else "")

func _light(dt:float):
	var g=players[0]
	if g.stun>0 or practice:
		return
	var dmg=0.0
	for j in lamps.size():
		var pt:Vector2=Harbor.SWITCHES[j]
		if lamps[j].on>0 and pt.distance_to(g.pos)<LAMP_R and land.clear(g.pos,pt,opened):
			dmg+=26
	for p in players:
		if p.id==0 or p.hp<=0 or not p.lit:
			continue
		var d:Vector2=g.pos-p.pos
		if d.length()>9 or not land.clear(p.pos,g.pos,opened):
			continue
		var facing=d.normalized().dot(Harbor.forward(p.yaw))*cos(p.pitch)
		if d.length()<1.2 or facing>0.91:
			dmg+=10.0
	if dmg>0:
		if g.burn<=0:
			event("shriek",g.pos,0,25)
		g.burn=0.6
		g.hp=maxf(0,g.hp-dmg*dt)
		if g.hp<=0:
			g.stun=7.0
			g.burst=0.0
			g.speed=0.0
			scores.banish+=1
			event("smash",g.pos,0,26,"banish")
	else:
		g.hp=minf(100,g.hp+1.5*dt)

func _bottles(dt:float):
	for k in range(shots.size()-1,-1,-1):
		var b=shots[k]
		var next:Vector2=b.pos+b.v*dt
		b.vy-=15.5*dt
		b.height+=b.vy*dt
		var ceiling=Harbor.inside(next) and b.height>3.65
		if b.height<=0 or ceiling or not land.clear(b.pos,next,opened):
			event("glass",b.pos,b.owner,32)
			shots.remove_at(k)
		else:
			b.pos=next

func velocity(p:Dictionary) -> Vector2:
	if p.stun>0 or p.hp<=0:
		return Vector2.ZERO
	var speed=3.2
	if p.id==0:
		if p.burst>0:
			return Harbor.forward(p.yaw)*12.5
		speed=4.45 if p.burn<=0 else 3.25
		if p.owner==0:
			speed*=0.96
	elif p.keys&SNEAK:
		speed=1.65
	elif p.keys&RUN and not p.winded:
		speed=5.25
	return p.move.rotated(-p.yaw)*speed

func _walk(p:Dictionary,dt:float):
	var v=velocity(p)
	var old:Vector2=p.pos
	p.pos=land.slide(old,v*dt,opened)
	var travel=old.distance_to(p.pos)
	p.speed=travel/dt
	if p.id>0:
		if p.speed>4.0:
			p.stamina=maxf(0,p.stamina-20*dt)
			if p.stamina<=0:
				p.winded=true
		else:
			p.stamina=minf(100,p.stamina+13*dt)
			if p.stamina>=40:
				p.winded=false
	if p.id>0 and p.lit:
		p.energy=maxf(0,p.energy-1.15*dt)
		if p.energy<=0:
			p.lit=false
			event("click",p.pos,p.id,4,"flat")
	if travel>0.001:
		p.step-=travel
		if p.step<=0:
			p.step=1.7 if p.id==0 else 1.48
			var radius=13.0 if p.id==0 else (4.1 if p.keys&SNEAK else (21.0 if p.speed>4 else 11.0))
			event("drag" if p.id==0 else ("wood" if Harbor.inside(p.pos) else "step"),p.pos,p.id,radius)

func advance(dt:float):
	if result!="":
		return
	tick+=1
	time+=dt
	for j in locks.size():
		locks[j]=maxf(0,locks[j]-dt)
	for l in lamps:
		if l.on>0:
			l.on=maxf(0,l.on-dt)
			if l.on<=0:
				l.cd=17.0
		elif l.cd>0:
			l.cd=maxf(0,l.cd-dt)
			if l.cd<=0:
				l.broken=false
	for p in players:
		if p.id==0 and practice:
			continue
		for k in ["cd","dash","burst","burn","slow","inv","talk","voice_cd","knock","swing"]:
			if p[k]>0:
				p[k]=maxf(0,p[k]-dt)
		if p.stun>0:
			p.stun=maxf(0,p.stun-dt)
			if p.stun<=0:
				p.pos=Harbor.NEST
				p.hp=100.0
				event("shriek",p.pos,p.id,20,"return")
			continue
		if p.hp<=0:
			continue
		if p.owner==0:
			brains.control(self,p,dt)
		_walk(p,dt)
	_bottles(dt)
	_light(dt)
	if not practice:
		if not players.any(func(p):return p.id>0 and p.hp>0):
			finish("caught")
		elif time>=ROUND_TIME:
			finish("timeout")

func finish(reason:String):
	if result=="":
		result=reason
		event("relay" if reason=="escape" else "shriek",Harbor.EXIT,-1,30)

# Wire order is shared by the server and guest. Geometry never crosses the wire.
func snapshot() -> Array:
	return [tick,time,installed,result,players,items,opened,lamps,shots,scores]

func accept(state:Array):
	if state.size()!=10 or state[0]<tick:
		return
	tick=state[0]
	time=state[1]
	installed=state[2]
	result=state[3]
	players=state[4]
	items=state[5]
	opened=state[6]
	lamps=state[7]
	shots=state[8]
	scores=state[9]

# Use the stable player schema established by start() on both peers.
# Initial pickup positions are already known by the client.
func wire_state() -> PackedByteArray:
	var actors=[]
	for p in players:
		actors.append(p.values())
	var extra=[]
	var mask=0
	for j in items.size():
		var obj=items[j]
		if obj.live:
			mask|=1<<j
		if j>=land.loot.size() or obj.pos!=land.loot[j].pos or obj.charge!=100:
			extra.append([j,obj])
	var state=[tick,time,installed,actors,mask,extra,opened,lamps,shots,scores]
	return var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE)

func read_wire(packet:PackedByteArray):
	var state=bytes_to_var(packet.decompress_dynamic(65536,FileAccess.COMPRESSION_DEFLATE))
	if not state is Array or state.size()!=10 or state[0]<tick:
		return
	tick=state[0]
	time=state[1]
	installed=state[2]
	var fields=players[0].keys()
	for i in players.size():
		for j in fields.size():
			players[i][fields[j]]=state[3][i][j]
	for pair in state[5]:
		if pair[0]==items.size():
			items.append(pair[1])
		else:
			items[pair[0]]=pair[1]
	for j in items.size():
		items[j].live=(state[4]&(1<<j))!=0
	opened=state[6]
	lamps=state[7]
	shots=state[8]
	scores=state[9]
