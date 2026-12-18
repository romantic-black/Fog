extends RefCounted

const Harbor=preload("res://scripts/harbor.gd")
var memory:Array=[]
var rng=RandomNumberGenerator.new()

func reset(n:int):
	memory.clear()
	for i in n:
		memory.append({"think":0.0,"goal":Vector2.ZERO,"path":PackedVector2Array(),"route_cd":0.0,
			"track":Vector2.ZERO,"until":-1.0,"weight":0.0,"patrol":0,"pause":0.0,
			"flee":0.0,"avoid":0.0,"plan":-1,"last":Vector2.ZERO,"stuck":0,
			"last_noise":-10.0,"distracted":0.0,"ban":Vector2.INF,"ban_time":0.0,
			"hide":0.0,"duct_goal":-1,"duct_until":0.0})

# No survivor queries. Steps, vents, speech, switches and thrown glass all
# compete for the same short, deliberately imprecise auditory memory.
func hear(s,pt:Vector2,gain:float,kind:String):
	var m=memory[0]
	if s.time<m.ban_time and pt.distance_to(m.ban)<s.LAMP_R:
		return
	var g=s.players[0]
	if g.pain>0 or g.vent>=0:
		return
	var dist:float=g.pos.distance_to(pt)
	var strength=gain
	if kind=="glass":
		strength+=0.98
		m.distracted=s.time+2.15
	elif s.time<m.distracted:
		return
	if s.time<m.until and strength<m.weight-0.14:
		return
	var error=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))*rng.randf_range(0.07,0.17+dist*0.064)
	if kind in ["step","wood","talk"]:
		error*=0.45
	m.track=pt+error
	m.until=s.time+clampf(dist/2.35+2.6,3.0,10.0)
	m.weight=strength
	m.last_noise=s.time

func repel(s,center:Vector2):
	var m=memory[0]
	m.ban=center
	m.ban_time=s.time+6
	m.until=-1
	m.patrol=(m.patrol+2)%Harbor.ROUTE.size()
	m.route_cd=0

func _hunt(s,p:Dictionary,m:Dictionary):
	m.weight=maxf(0,m.weight-0.038)
	p.keys=0
	if p.burst>0:
		return
	if m.until>s.time:
		m.goal=m.track
		var d:Vector2=m.track-p.pos
		var reach=5.7 if p.mist>=50 else 3.05
		if d.length()<=reach and s.time-m.last_noise<1.75 and p.dash<=0 and s.land.clear(p.pos,m.track,s.opened):
			p.yaw=Harbor.yaw_to(d)
			s.act(0,s.POUNCE)
			m.pause=0.48
		elif d.length()<0.56:
			p.keys=s.LISTEN
			m.pause=0.21
			if s.time-m.last_noise>0.93:
				m.until=-1
	else:
		if p.pos.distance_to(Harbor.ROUTE[m.patrol])<1.1 or m.stuck>2:
			m.patrol=(m.patrol+1)%Harbor.ROUTE.size()
		m.goal=Harbor.ROUTE[m.patrol]

func _scavenge(s,p:Dictionary,m:Dictionary):
	if s.time<2.1+p.id:
		m.goal=p.pos
		return
	var g=s.players[0]
	var dist:float=g.pos.distance_to(p.pos)
	var danger=not s.practice and g.vent<0 and g.pain<=0 and dist<7.1 and s.land.clear(p.pos,g.pos,s.opened)
	p.keys=s.SNEAK if (p.fuse and not Harbor.inside(p.pos)) or (p.hp<100 and Harbor.inside(p.pos)) or m.hide>s.time else 0
	if m.duct_goal>=0 and m.duct_until>s.time and p.grate_cd<=0:
		m.goal=Harbor.DUCTS[m.duct_goal>>1][m.duct_goal&1]
		if p.pos.distance_to(m.goal)<1.47 and s.land.clear(p.pos,m.goal,s.opened):
			s.use(p,"duct",m.duct_goal)
			m.duct_goal=-1
		return
	if danger and not s.protected_at(p.pos) and m.hide<=s.time:
		m.flee=s.time+(0.89 if dist<3.4 else 0.0)
		m.hide=s.time+4.75
		if p.grate_cd<=0:
			for j in 3:
				for side in 2:
					var hatch:Vector2=Harbor.DUCTS[j][side]
					if p.pos.distance_to(hatch)<5.5 and s.land.clear(p.pos,hatch,s.opened):
						m.duct_goal=j*2+side
						m.duct_until=s.time+5.6
						m.goal=hatch
						p.keys=s.SNEAK
						return
		if p.glass>0 and p.cd<=0 and m.avoid<=0:
			p.yaw=Harbor.yaw_to((p.pos-g.pos).rotated(1.2))
			s.act(p.id,s.THROW)
			m.avoid=14
		var escape_score=-INF
		for pt in Harbor.ROUTE:
			var score:float=pt.distance_to(g.pos)-pt.distance_to(p.pos)*0.87
			if score>escape_score and pt.distance_to(p.pos)>4.0:
				m.goal=pt
				escape_score=score
		for j in s.lamps.size():
			var pt:Vector2=Harbor.SWITCHES[j]
			if pt.distance_to(p.pos)<5.1 and s.lamps[j].cd<=0 and s.land.clear(p.pos,pt,s.opened):
				m.goal=pt
				if pt.distance_to(p.pos)<2.1 and s.lamps[j].on<=0:
					s.use(p,"lamp",j)
				break
	if s.time<m.flee:
		if s.protected_at(p.pos):
			m.pause=0.22
		else:
			p.keys=s.RUN if p.hp>=100 else s.SNEAK
		return
	if m.hide>s.time:
		p.keys=s.SNEAK
	for j in s.items.size():
		var obj=s.items[j]
		if obj.live and p.pos.distance_to(obj.pos)<1.85 and obj.kind=="glass" and p.glass<1:
			s.use(p,obj.kind,j)
	for q in s.players:
		if q.id>0 and q.hp<=0 and (q.pos.distance_to(p.pos)<11 or not p.fuse):
			m.goal=q.pos
			m.plan=-1
			if p.pos.distance_to(m.goal)<1.7:
				s.use(p,"rescue",q.id)
			return
	if s.installed>=s.NEEDED:
		m.goal=Harbor.EXIT
		m.plan=-1
		p.keys=s.RUN
		if p.pos.distance_to(m.goal)<1.65:
			s.use(p,"exit",0)
		return
	if p.fuse:
		m.plan=-1
		m.goal=Harbor.PANEL+Vector2(0,0.65)
		if p.pos.distance_to(m.goal)<1.45 and s.land.clear(p.pos,Harbor.PANEL,s.opened):
			s.use(p,"panel",0)
			m.pause=1.1
		return
	if m.plan<0 or not s.items[m.plan].live:
		var best=INF
		m.plan=-1
		for j in s.items.size():
			var obj=s.items[j]
			if not obj.live or obj.kind!="fuse":
				continue
			var cost:float=p.pos.distance_to(obj.pos)
			for other in memory:
				if other.plan==j:
					cost+=60
			if signf(obj.pos.x)==(1 if p.id%2==0 else -1):
				cost-=1.0
			if cost<best:
				best=cost
				m.plan=j
	if m.plan>=0:
		var obj=s.items[m.plan]
		m.goal=obj.approach
		if p.pos.distance_to(obj.pos)<1.65 and s.land.clear(p.pos,obj.pos,s.opened):
			s.use(p,"fuse",m.plan)
			m.pause=1.25
	else:
		m.goal=Harbor.PANEL+Vector2(0,2.4)

func _shortcut(s,p:Dictionary,m:Dictionary) -> bool:
	if p.grate_cd>0:
		return false
	for j in Harbor.DUCTS.size():
		var d=Harbor.DUCTS[j]
		if (p.id==0)!=d[2]:
			continue
		for side in 2:
			var here:Vector2=d[side]
			var there:Vector2=d[1-side]
			var walk:float=p.pos.distance_to(here)
			var gain:float=p.pos.distance_to(m.goal)-there.distance_to(m.goal)-walk
			if gain<d[3]*(1.45 if p.id==0 else 0.77) or walk>9.0:
				continue
			if walk<1.45 and s.land.clear(p.pos,here,s.opened):
				s.use(p,"duct",j*2+side)
				m.route_cd=0.0
				return true
			m.goal=here
			return false
	return false

func control(s,p:Dictionary,dt:float):
	var m=memory[p.id]
	m.route_cd-=dt
	m.think-=dt
	m.pause-=dt
	m.avoid-=dt
	if m.think<=0:
		m.think=0.14
		if p.id==0:
			_hunt(s,p,m)
		else:
			_scavenge(s,p,m)
		if m.pause<=0 and _shortcut(s,p,m):
			return
	if m.pause>0 or (p.id==0 and s.time<5.0):
		p.move=Vector2.ZERO
		return
	var goal:Vector2=m.goal
	if p.pos.distance_to(goal)<0.35:
		p.move=Vector2.ZERO
		return
	if m.route_cd<=0:
		m.route_cd=0.34
		m.path=s.land.route(p.pos,goal)
		m.stuck=m.stuck+1 if p.pos.distance_to(m.last)<0.125 else 0
		m.last=p.pos
	var aim:Vector2=goal
	if not s.land.clear(p.pos,goal,[],-1,Harbor.RADIUS+0.02):
		var path:PackedVector2Array=m.path
		if not path.is_empty():
			aim=path[mini(1,path.size()-1)]
			for n in range(mini(9,path.size()-1),0,-1):
				if s.land.clear(p.pos,path[n],[],-1,Harbor.RADIUS):
					aim=path[n]
					break
	if m.stuck>=3:
		aim=m.path[0] if m.path.size()>0 else goal
		if m.stuck>=5:
			m.stuck=0
	var d:Vector2=aim-p.pos
	p.yaw=lerp_angle(p.yaw,Harbor.yaw_to(d),minf(dt*12,1))
	p.move=(d.normalized()*minf(1,d.length()/maxf(0.01,dt*4))).rotated(p.yaw)
	for j in s.opened.size():
		if not s.opened[j]:
			var door=s.land.doors[j]
			if door.pos.distance_to(p.pos)<2.25 and Harbor.crosses(p.pos,p.pos+d.normalized()*1.6,door.box.grow(0.38)):
				s.use(p,"door",j)
				m.pause=0.33
