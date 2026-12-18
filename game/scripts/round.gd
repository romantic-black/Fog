extends RefCounted

const Harbor = preload("res://scripts/harbor.gd")
const Brains = preload("res://scripts/brains.gd")
const RUN=1
const SNEAK=2
const LISTEN=4
const USE=1
const FLAME=2
const THROW=3
const POUNCE=4
const KNOCK=6
const DROP=7
const NEEDED=3
const ROUND_TIME=420.0
const LAMP_R=3.95
const LAMP_TIME=18.0
const COOLDOWN=36.0
const REACH=2.28
const SPAWNS=[Vector2(0,17.45),Vector2(-1.8,18.6),Vector2(1.8,18.6),Vector2(-0.95,16.7)]
var land
var brains
var players:Array=[]
var items:Array=[]
var opened:Array=[]
var locks:Array=[]
var lamps:Array=[]
var shots:Array=[]
var events:Array=[]
var time=0.0
var installed=0
var result=""
var practice=false
var shot_id=0
var scores={"revives":0,"ducts":0,"throws":0,"retreats":0,"hits":0}
var tick=0

func _init(world):
	land=world
	brains=Brains.new()

func start(owners:Array, safe:bool=false):
	practice=safe
	players.clear()
	shots.clear()
	events.clear()
	lamps.clear()
	installed=0
	result=""
	tick=0
	time=0
	shot_id=0
	for k in scores:
		scores[k]=0
	items=land.loot.duplicate(true)
	opened.resize(land.doors.size())
	opened.fill(false)
	locks.resize(opened.size())
	locks.fill(0.0)
	for j in Harbor.SWITCHES.size():
		lamps.append({"on":14.0 if j==0 else 0.0,"cd":0.0})
	for i in owners.size():
		var ghost=i==0
		var p={
			"id":i,"owner":owners[i],"pos":Harbor.NEST if ghost else SPAWNS[i-1],
			"yaw":PI if ghost else 0.0,"pitch":0.0,"move":Vector2.ZERO,"keys":0,
			"hp":100.0,"inv":0.0,"cd":0.0,"dash":0.0,"burst":0.0,"rush":Vector2.ZERO,
			"mist":60.0,"pain":0.0,"retreat":Vector2.ZERO,"lit":not ghost,"fuse":false,"glass":0,
			"step":0.0,"speed":0.0,"talk":0.0,"voice_cd":0.0,"breath":1.9+i*0.5,
			"stamina":100.0,"winded":false,"swing":0.0,"knock":0.0,"slow":0.0,
			"vent":-1,"end":0,"progress":0.0,"grate_cd":0.0,"clang":0.0,"exit_warn":false,
			"echo":0.0,"echo_pos":Vector2.ZERO,"echo_yaw":0.0,"echo_action":false,"rescues":0,"delivered":0}
		players.append(p)
	brains.reset(players.size())

func set_input(i:int,axis:Vector2,yaw:float,pitch:float,keys:int):
	if i<0 or i>=players.size() or not axis.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	var p=players[i]
	p.move=axis.limit_length()
	p.yaw=wrapf(yaw,-PI,PI)
	p.pitch=clampf(pitch,-1.15,1.15)
	p.keys=keys&7

func sound_gain(listener:int,pt:Vector2,radius:float) -> float:
	var p=players[listener]
	var clear_path=land.clear(p.pos,pt,opened)
	var scale=1.0
	if listener==0:
		scale=1.84 if p.keys&LISTEN else 1.4
	var reach=radius*scale*(1.0 if clear_path else 0.61)
	return clampf(1.0-p.pos.distance_to(pt)/maxf(0.01,reach),0,1)*(1.0 if clear_path else 0.55)

func event(kind:String,pos:Vector2,source:int=-1,volume:float=0,note:String=""):
	events.append([kind,pos,source,volume,note])
	if source!=0 and volume>0 and not practice:
		var g=players[0]
		var gain=sound_gain(0,pos,volume)
		if gain>0:
			if source>0 and kind in ["wood","step","hit","click","toss","pickup","knock","rescue"]:
				_imprint(players[source],kind not in ["wood","step"])
			g.mist=minf(100,g.mist+gain*9.0)
			if g.owner==0:
				brains.hear(self,pos,gain,kind)

func _imprint(p:Dictionary,action:bool):
	if p.vent<0:
		p.echo=0.44
		p.echo_pos=p.pos
		p.echo_yaw=p.yaw
		p.echo_action=action

func can_talk(i:int) -> bool:
	return i>=0 and i<players.size() and result.is_empty()

func speak(i:int):
	if not can_talk(i):
		return
	var p=players[i]
	p.talk=0.24
	if i!=0 and p.voice_cd<=0:
		p.voice_cd=0.23
		# The PCM itself travels on a separate, range-gated channel.
		var gain=earshot(i,0)
		if gain>0:
			_imprint(p,true)
			if players[0].owner==0:
				brains.hear(self,p.pos,gain,"talk")
			else:
				events.append(["talk",p.pos,i,10.0,""])

func earshot(sender:int,listener:int) -> float:
	var a:Vector2=players[sender].pos
	var b:Vector2=players[listener].pos
	var clear_path=land.clear(a,b,opened)
	var radius=(15.0 if listener==0 else 10.0)*(1.0 if clear_path else 0.58)
	return clampf(1.0-a.distance_to(b)/radius,0,1)*(1.0 if clear_path else 0.55)

func target(i:int) -> Dictionary:
	if i<0 or i>=players.size():
		return {}
	var p=players[i]
	if p.hp<=0 or p.vent>=0 or p.pain>0 or p.burst>0:
		return {}
	var best={"score":99.0}
	if i!=0:
		for q in players:
			if q.id!=0 and q.hp<=0:
				_offer(best,p,"rescue",q.id,q.pos,-1,1.3)
		if installed<NEEDED:
			_offer(best,p,"panel",0,Harbor.PANEL)
		_offer(best,p,"exit",0,Harbor.EXIT)
		for j in items.size():
			var item=items[j]
			if item.live:
				_offer(best,p,item.kind,j,item.pos)
		for j in Harbor.SWITCHES.size():
			_offer(best,p,"lamp",j,Harbor.SWITCHES[j])
	for j in Harbor.DUCTS.size():
		var d=Harbor.DUCTS[j]
		if (i==0)==d[2]:
			for side in 2:
				_offer(best,p,"duct",j*2+side,d[side],-1,0.1)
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
	if dist>REACH or (kind=="duct" and dist>1.7):
		return
	var facing=d.normalized().dot(Harbor.forward(p.yaw))
	if facing<0.55 and dist>0.83:
		return
	var score=dist+1.4*(1.0-facing)-bonus
	if score<best.score and land.clear(p.pos,pos,opened,ignore):
		best.merge({"score":score,"kind":kind,"index":j,"pos":pos},true)

func act(i:int,action:int):
	if i<0 or i>=players.size() or result!="" or (practice and i==0):
		return
	var p=players[i]
	if p.hp<=0 or p.pain>0 or p.vent>=0 or p.burst>0:
		return
	match action:
		USE:
			var obj=target(i)
			if not obj.is_empty():
				use(p,obj.kind,obj.index)
		FLAME:
			if i>0 and p.slow<=0:
				p.lit=not p.lit
				p.slow=0.36
				event("click",p.pos,i,5.0)
		THROW:
			if i>0 and p.glass>0 and p.cd<=0:
				p.glass-=1
				p.cd=0.75
				p.swing=0.48
				shot_id+=1
				var a=clampf(p.pitch+0.24,-0.85,1.12)
				shots.append({"id":shot_id,"pos":p.pos,"height":1.36,"v":Harbor.forward(p.yaw)*11*cos(a),"vy":11*sin(a),"owner":i})
				event("toss",p.pos,i,2.5)
				scores.throws+=1
		POUNCE:
			if i==0 and p.dash<=0:
				var charged=p.mist>=50
				p.dash=3.65
				p.burst=0.49 if charged else 0.28
				p.rush=Harbor.forward(p.yaw)*(12.0 if charged else 9.0)
				p.mist=maxf(0,p.mist-46.0)
				p.swing=0.54
				event("shriek",p.pos,0,17)
				_contact(p)
		KNOCK:
			if p.knock<=0:
				event("knock",p.pos,i,19)
				p.knock=2.6
		DROP:
			if i>0 and p.fuse and p.slow<=0:
				_drop(p)
				p.slow=0.35

func _drop(p:Dictionary):
	var point=land.slide(p.pos,Harbor.forward(p.yaw)*0.92,opened)
	p.fuse=false
	var obj={"kind":"fuse","pos":point,"mesh":point,"approach":point,"h":0.0,"live":true,"charge":-1.0}
	for j in items.size():
		if items[j].kind=="fuse" and not items[j].live:
			items[j]=obj
			event("pickup",point,p.id,7)
			return

func use(p:Dictionary,kind:String,j:int):
	var i:int=p.id
	if p.hp<=0 or p.vent>=0 or p.pain>0 or p.burst>0 or result!="":
		return
	var point:Vector2
	match kind:
		"door":
			var door=land.doors[j]
			if locks[j]>0 or door.pos.distance_to(p.pos)>3.45 or not land.clear(p.pos,door.pos,opened,j):
				return
			if opened[j]:
				for q in players:
					if q.vent<0 and door.box.grow(Harbor.RADIUS+0.06).has_point(q.pos):
						event("note",p.pos,i,0,"blocked")
						return
				for item in items:
					if item.live and door.box.grow(0.35).has_point(item.pos):
						event("note",p.pos,i,0,"blocked")
						return
			opened[j]=not opened[j]
			locks[j]=0.7
			event("door",door.pos,i,18)
			return
		"duct":
			var n=j>>1
			var side=j&1
			var duct=Harbor.DUCTS[n]
			if (i==0)!=duct[2] or p.grate_cd>0 or p.pos.distance_to(duct[side])>1.7 or not land.clear(p.pos,duct[side],opened):
				return
			p.vent=n
			p.echo=0
			p.end=side
			p.progress=0.0
			p.clang=1.0
			p.exit_warn=false
			p.pos=duct[side]
			p.speed=0.0
			event("grate",p.pos,i,14)
			scores.ducts+=1
			return
		"lamp":point=Harbor.SWITCHES[j]
		"panel":point=Harbor.PANEL
		"exit":point=Harbor.EXIT
		"rescue":point=players[j].pos
		_:point=items[j].pos
	if i==0 or point.distance_to(p.pos)>REACH or not land.clear(p.pos,point,opened):
		return
	match kind:
		"lamp":
			var l=lamps[j]
			if l.cd<=0 and l.on<=0:
				l.on=LAMP_TIME
				event("switch",point,i,19)
				_repel()
		"panel":
			if p.fuse and installed<NEEDED:
				p.fuse=false
				installed+=1
				p.delivered+=1
				event("relay",point,i,26,"gate" if installed==NEEDED else "power")
		"exit":
			if installed>=NEEDED:
				finish("escape")
		"rescue":
			var q=players[j]
			if q.hp<=0 and j!=0:
				q.hp=50.0
				q.inv=5.0
				q.lit=true
				p.rescues+=1
				scores.revives+=1
				event("rescue",point,i,12,"saved")
		_:
			var obj=items[j]
			if not obj.live or obj.kind!=kind:
				return
			if kind=="fuse" and not p.fuse and installed<NEEDED:
				p.fuse=true
			elif kind=="glass" and p.glass<2:
				p.glass+=1
			else:
				return
			obj.live=false
			event("pickup",point,i,6,kind)

func _transit(p:Dictionary,dt:float):
	var d=Harbor.DUCTS[p.vent]
	var a:Vector2=d[p.end]
	var b:Vector2=d[1-p.end]
	# Auto-crawl keeps an idle or disconnected player from hiding indefinitely.
	var rate=1.0 if p.owner==0 else clampf(1.0-p.move.y*0.35,0.65,1.35)
	p.progress=minf(1,p.progress+dt*rate/d[3])
	p.pos=a.lerp(b,p.progress)
	p.clang-=dt
	if p.clang<=0:
		p.clang=0.93
		event("drag",p.pos,p.id,10*rate)
	if p.progress>0.74 and not p.exit_warn:
		p.exit_warn=true
		event("grate",b,p.id,16)
	if p.progress>=1.0:
		p.pos=b
		p.vent=-1
		p.grate_cd=6.5
		p.dash=maxf(0.42,p.dash)
		p.progress=0
		p.move=Vector2.ZERO
		brains.memory[p.id].route_cd=0.0
		if p.id==0:
			_repel()

func protected_at(point:Vector2) -> bool:
	return not land.safe_dark(point,lamps,opened,LAMP_R)

func _contact(g:Dictionary):
	if g.burst<=0 or g.pain>0 or protected_at(g.pos):
		return
	# Contact still requires a clear path when a sound imprint is visible through a wall.
	for q in players:
		if q.id==0 or q.hp<=0 or q.inv>0 or q.vent>=0:
			continue
		var offset:Vector2=q.pos-g.pos
		if offset.length()>1.07 or (offset.length()>0.42 and offset.normalized().dot(g.rush.normalized())<0.18):
			continue
		if not land.clear(g.pos,q.pos,opened) or protected_at(q.pos):
			continue
		q.hp-=50
		q.inv=4.1
		g.burst=0
		g.slow=1.32
		g.speed=0
		scores.hits+=1
		if q.hp<=0:
			q.lit=false
			q.speed=0
			if q.fuse:
				_drop(q)
		event("hit",q.pos,q.id,14,"down" if q.hp<=0 else "")
		return

# Light interrupts a leap and forces a short retreat. No light source deals damage.
func _repel():
	var g=players[0]
	if practice or g.vent>=0 or g.pain>0:
		return
	for j in lamps.size():
		var center:Vector2=Harbor.LIGHTS[j]
		if lamps[j].on<=0 or center.distance_to(g.pos)>=LAMP_R or not land.clear(center,g.pos,opened):
			continue
		var away:Vector2=(g.pos-center).normalized()
		if away==Vector2.ZERO:
			away=-Harbor.forward(g.yaw)
		g.retreat=Harbor.NEST
		for step in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6,7,-7,8]:
			var next:Vector2=g.pos
			var v=away.rotated(step*PI/8.0)
			for k in 46:
				next=land.slide(next,v*0.21,opened)
				if not protected_at(next) and next.distance_to(center)>LAMP_R+0.46:
					g.retreat=next
					break
			if g.retreat!=Harbor.NEST:
				break
		g.pain=1.36
		g.burst=0
		g.mist=0
		g.dash=maxf(g.dash,2.4)
		g.slow=0
		scores.retreats+=1
		event("shriek",g.pos,0,24,"recoil")
		brains.repel(self,center)
		return

func _bottles(dt:float):
	for k in range(shots.size()-1,-1,-1):
		var b=shots[k]
		var next:Vector2=b.pos+b.v*dt
		b.vy-=15.5*dt
		b.height+=b.vy*dt
		if b.height<=0 or b.height>3.5 or not land.throw_clear(b.pos,next,b.height,opened):
			event("glass",b.pos,b.owner,31)
			shots.remove_at(k)
		else:
			b.pos=next

func velocity(p:Dictionary) -> Vector2:
	if p.hp<=0 or p.vent>=0:
		return Vector2.ZERO
	var speed=1.95
	if p.id==0:
		if p.pain>0:
			return (p.retreat-p.pos).limit_length()*7
		if p.burst>0:
			return p.rush
		speed=0.74 if p.keys&LISTEN else (2.43 if p.mist>45 else 1.9)
		if p.slow>0:
			speed=0.55
	elif p.keys&SNEAK:
		speed=0.9
	elif p.keys&RUN and not p.winded:
		speed=3.55
	return p.move.rotated(-p.yaw)*speed

func _walk(p:Dictionary,dt:float):
	var old:Vector2=p.pos
	p.pos=land.slide(old,velocity(p)*dt,opened)
	var travel=old.distance_to(p.pos)
	p.speed=travel/dt
	if p.id==0:
		_repel()
		if p.pain>0:
			return
		p.mist=minf(100,p.mist+dt*5)
		if p.burst>0:
			_contact(p)
			p.burst=maxf(0,p.burst-dt)
			if travel<dt*1.4 or p.burst<=0:
				p.burst=0
				p.slow=maxf(p.slow,0.7)
		if p.speed>0.1:
			p.step-=travel
			if p.step<=0:
				p.step=2.25
				event("drag",p.pos,0,5.6 if not p.keys&LISTEN else 2.3)
		return
	if p.speed>2.5:
		p.stamina=maxf(0,p.stamina-30*dt)
		if p.stamina<=0:
			p.winded=true
	else:
		p.stamina=minf(100,p.stamina+11*dt)
		if p.stamina>=45:
			p.winded=false
	if not p.echo_action and (travel<=0.001 or p.keys&SNEAK):
		p.echo=minf(0.08,p.echo)
	if travel>0.001 and not p.keys&SNEAK:
		p.step-=travel
		if p.step<=0:
			p.step=1.18 if p.speed>2.5 else 0.97
			var radius=20.0 if p.speed>2.5 else 9.6
			event("wood" if Harbor.inside(p.pos) else "step",p.pos,p.id,radius)
	else:
		p.step=0.0

func advance(dt:float):
	if result!="":
		return
	tick+=1
	time+=dt
	for j in locks.size():
		locks[j]=maxf(0,locks[j]-dt)
	for j in lamps.size():
		var l=lamps[j]
		if l.on>0:
			l.on=maxf(0,l.on-dt)
			if l.on<=0:
				l.cd=COOLDOWN
				event("switch",Harbor.LIGHTS[j],-1,12)
		else:
			l.cd=maxf(0,l.cd-dt)
	for p in players:
		if p.id==0 and practice:
			continue
		for k in ["cd","dash","slow","inv","talk","voice_cd","knock","swing","grate_cd","echo"]:
			if p[k]>0:
				p[k]=maxf(0,p[k]-dt)
		if p.vent>=0:
			_transit(p,dt)
			continue
		if p.pain>0:
			p.pain=maxf(0,p.pain-dt)
			p.pos=land.slide(p.pos,(p.retreat-p.pos).limit_length(dt*7),opened)
			if p.pain<=0 and protected_at(p.pos):
				# If a shutter closed across the retreat path, dissolve back to the north intake.
				p.pos=Harbor.NEST
			continue
		if p.hp<=0:
			continue
		if p.owner==0:
			brains.control(self,p,dt)
		if p.vent<0:
			_walk(p,dt)
	_bottles(dt)
	if not practice:
		if not players.any(func(q):return q.id>0 and q.hp>0):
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
