extends RefCounted

const Harbor = preload("res://scripts/harbor.gd")
var memory:Array=[]
var rng=RandomNumberGenerator.new()

func reset(n:int):
	memory.clear()
	for i in n:
		memory.append({"think":0.0,"goal":Vector2.ZERO,"path":PackedVector2Array(),"route_cd":0.0,
			"track":Vector2.ZERO,"until":-1.0,"weight":0.0,"patrol":0,"pause":0.0,
			"delay":0.0,"flee":0.0,"avoid":0.0,"plan":-1,"last":Vector2.ZERO,"stuck":0.0,
			"face_threat":false,"threat":Vector2.ZERO,"distracted":0.0})

func hear(s,pt:Vector2,radius:float,kind:String):
	if s.practice:
		return
	var g=s.players[0]
	var m=memory[0]
	var d:float=g.pos.distance_to(pt)
	var range_m=radius*1.4*(1.0 if s.land.clear(g.pos,pt,s.opened) else 0.63)
	if d>range_m or g.stun>0:
		return
	var weight=1.0-d/range_m
	if kind=="glass":
		weight+=1.25
		m.distracted=s.time+1.65
	elif s.time<m.distracted:
		return
	if s.time<m.until and weight<m.weight-0.18:
		return
	var miss=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))*rng.randf_range(0.15,0.45+d*0.055)
	m.track=pt+miss
	m.until=s.time+clampf(d/3.6+1.8,2.5,8.0)
	m.weight=weight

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
	if m.pause>0 or (p.id==0 and s.time<5.0):
		p.move=Vector2.ZERO
		return
	var goal:Vector2=m.goal
	if p.pos.distance_to(goal)<0.38:
		p.move=Vector2.ZERO
		return
	if m.route_cd<=0:
		m.route_cd=0.38
		m.path=s.land.route(p.pos,goal)
		if p.pos.distance_to(m.last)<0.16:
			m.stuck+=1
		else:
			m.stuck=0
		m.last=p.pos
	var aim:Vector2=goal
	if not s.land.clear(p.pos,goal,[], -1, Harbor.RADIUS+0.02):
		var path:PackedVector2Array=m.path
		if not path.is_empty():
			aim=path[mini(1,path.size()-1)]
			for n in range(mini(10,path.size()-1),0,-1):
				if s.land.clear(p.pos,path[n],[], -1,Harbor.RADIUS):
					aim=path[n]
					break
	if m.stuck>=3:
		aim=m.path[0] if m.path.size()>0 else goal
		if m.stuck>=5:
			m.stuck=0
	var d:Vector2=aim-p.pos
	var facing:Vector2=m.threat-p.pos if m.face_threat else d
	p.yaw=lerp_angle(p.yaw,Harbor.yaw_to(facing),minf(dt*14.0,1.0))
	p.move=(d.normalized()*minf(1,d.length()/maxf(0.01,dt*5))).rotated(p.yaw)
	if p.id!=0 and p.keys==0:
		p.move*=0.78
	for j in s.opened.size():
		if not s.opened[j]:
			var door=s.land.doors[j]
			if door.pos.distance_to(p.pos)<2.25 and Harbor.crosses(p.pos,p.pos+d.normalized()*1.6,door.box.grow(0.38)):
				s.use(p,"door",j)
				m.pause=0.26

func _hunt(s,p:Dictionary,m:Dictionary):
	var prey=null
	var best=99.0
	var face=Harbor.forward(p.yaw)
	m.weight=maxf(0.0,m.weight-0.045)
	for q in s.players:
		if q.id==0 or q.hp<=0:
			continue
		var d:Vector2=q.pos-p.pos
		var dist=d.length()
		var reach=7.0 if q.lit else (3.3 if q.keys&s.SNEAK else 5.0)
		if s.time<m.distracted and dist>2.2:
			continue
		if dist>reach or dist>best or (dist>1.8 and face.dot(d.normalized())<0.22):
			continue
		if s.land.clear(p.pos,q.pos,s.opened):
			best=dist
			prey=q
	if prey!=null:
		m.track=prey.pos
		m.until=s.time+2.2
		m.weight=1.12
		if best<2.05:
			p.yaw=Harbor.yaw_to(prey.pos-p.pos)
			if p.cd<=0 and prey.inv<=0:
				s.act(0,s.STRIKE)
				m.pause=0.66
		elif best>3.8 and p.dash<=0 and face.dot((prey.pos-p.pos).normalized())>0.97 and rng.randf()<0.14:
			s.act(0,s.DASH)
	if m.until>s.time:
		m.goal=m.track
		if prey==null and p.pos.distance_to(m.goal)<0.8:
			m.until=-1
	else:
		if p.pos.distance_to(Harbor.ROUTE[m.patrol])<1.2 or m.stuck>3:
			m.patrol=(m.patrol+1)%Harbor.ROUTE.size()
		m.goal=Harbor.ROUTE[m.patrol]
	for j in s.lamps.size():
		if s.lamps[j].on<=0:
			continue
		var point:Vector2=Harbor.SWITCHES[j]
		if p.pos.distance_to(point)<2.45:
			s.use(p,"lamp",j)
		elif p.burn>0 and p.pos.distance_to(point)<s.LAMP_R and best>2.5:
			m.goal=point

func _scavenge(s,p:Dictionary,m:Dictionary):
	if s.time<1.2+p.id:
		m.goal=p.pos
		return
	var g=s.players[0]
	var dist:float=g.pos.distance_to(p.pos)
	var danger=not s.practice and g.stun<=0 and dist<8.0 and s.land.clear(p.pos,g.pos,s.opened) and (dist<4.0 or Harbor.forward(p.yaw).dot((g.pos-p.pos).normalized())>0.15)
	p.keys=0
	if danger:
		m.flee=s.time+2.15
		if p.torch and p.energy>0 and not p.lit:
			s.act(p.id,s.FLASH)
		if p.glass>0 and p.cd<=0 and m.avoid<=0:
			p.yaw=Harbor.yaw_to(p.pos-g.pos)
			s.act(p.id,s.THROW)
			m.avoid=9
		for j in s.lamps.size():
			if s.lamps[j].on<=0 and s.lamps[j].cd<=0 and Harbor.SWITCHES[j].distance_to(p.pos)<2.5:
				s.use(p,"lamp",j)
		if dist<6.4:
			var farthest=-INF
			for pt in Harbor.ROUTE:
				var score:float=pt.distance_to(g.pos)-pt.distance_to(p.pos)*0.87
				if score>farthest and pt.distance_to(p.pos)>5:
					m.goal=pt
					farthest=score
	m.face_threat=danger and p.lit
	if m.face_threat:
		m.threat=g.pos
	if s.time<m.flee:
		p.keys=s.RUN
		return
	for j in s.items.size():
		var obj=s.items[j]
		if obj.live and p.pos.distance_to(obj.pos)<1.5 and ((obj.kind=="glass" and p.glass<1) or (obj.kind=="cell" and p.energy<55)):
			s.use(p,obj.kind,j)
	for q in s.players:
		if q.id>0 and q.hp<=0 and (q.pos.distance_to(p.pos)<11 or not p.fuse) and (q.pos.distance_to(g.pos)>3.0 or g.stun>0):
			m.goal=q.pos
			m.plan=-1
			if p.pos.distance_to(m.goal)<1.8:
				s.use(p,"rescue",q.id)
			return
	if s.installed>=s.NEEDED:
		m.goal=Harbor.EXIT
		m.plan=-1
		p.keys=s.RUN
		if p.pos.distance_to(m.goal)<1.8:
			s.use(p,"exit",0)
		return
	if p.fuse:
		m.plan=-1
		m.goal=Harbor.PANEL+Vector2(0,0.6)
		if p.pos.distance_to(m.goal)<1.55:
			s.use(p,"panel",0)
			m.pause=1.0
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
				if other!=m and other.plan==j:
					cost+=60
			if signf(obj.pos.x)==(1.0 if p.id%2==0 else -1.0):
				cost-=2
			if cost<best:
				best=cost
				m.plan=j
		m.delay=s.time+1.5
	if m.plan>=0:
		m.goal=s.items[m.plan].pos
		if p.pos.distance_to(m.goal)<1.6 and s.time>m.delay:
			s.use(p,"fuse",m.plan)
			m.pause=1.65
	else:
		m.goal=Harbor.PANEL+Vector2(0,3)
