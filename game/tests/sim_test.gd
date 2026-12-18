extends SceneTree
const Harbor=preload("res://scripts/harbor.gd")
const RoundSim=preload("res://scripts/round.gd")
var failures=0

func check(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func wait_sim(s,n:int):
	for k in n:
		s.advance(1.0/60)

func _initialize():
	var land=Harbor.new()
	var s=RoundSim.new(land)
	s.start([1,2,3])
	for item in s.items:
		var path=land.route(Harbor.EXIT,item.approach)
		check(not land.blocked(item.approach,s.opened) and not path.is_empty() and path[-1].distance_to(item.approach)<0.6,"path "+str(item.approach))
		check(item.h>0.7 and land.blocked(item.mesh,[],0.01),"supported "+str(item.pos))
	for d in Harbor.DUCTS:
		for i in 2:
			check(not land.blocked(d[i],s.opened),"duct "+str(d[i]))
	for j in Harbor.LIGHTS.size():
		check(not land.blocked(Harbor.LIGHTS[j],s.opened),"light "+str(j))
		check(not land.blocked(Harbor.SWITCHES[j],s.opened,0.01),"switch "+str(j))
	var p=s.players[1]
	var g=s.players[0]
	p.pos=Vector2(-10,4)
	p.yaw=PI
	check(s.target(1).get("kind")=="door","door prompt")
	check(not land.clear(p.pos,Vector2(-10,6),s.opened),"door blocks")
	s.act(1,s.USE)
	check(s.opened[4] and land.clear(p.pos,Vector2(-10,6),s.opened),"open")
	p.pos=Vector2(-10,5)
	s.locks[4]=0
	s.act(1,s.USE)
	check(s.opened[4],"prevent crush")
	p.pos=s.items[-2].approach
	p.yaw=0
	s.act(1,s.USE)
	check(p.glass==1,"take bottle")
	s.act(1,s.THROW)
	wait_sim(s,120)
	check(p.glass==0 and s.events.any(func(e):return e[0]=="glass"),"glass shatters")
	s.start([1,2,3])
	g=s.players[0]
	p=s.players[1]
	g.pos=Vector2(-10,3.8)
	p.pos=Vector2(-10,6.1)
	p.move=Vector2.RIGHT
	wait_sim(s,2)
	check(not land.clear(g.pos,p.pos,s.opened) and p.echo>0,"audible across wall")
	var shadow=RoundSim.new(land)
	shadow.start([1,2,3])
	shadow.read_wire(s.wire_state())
	check(shadow.players[1].echo>0 and shadow.players[1].echo_pos==p.echo_pos,"echo sync")
	p.move=Vector2.ZERO
	wait_sim(s,8)
	check(p.echo<=0,"instant stop")
	p.keys=s.SNEAK
	p.move=Vector2.RIGHT
	wait_sim(s,54)
	check(p.echo<=0,"silent crouch")
	s.speak(1)
	check(p.echo>0 and s.earshot(1,0)>0,"voice imprint")
	wait_sim(s,40)
	check(p.echo<=0,"voice gone")
	p.pos=Harbor.EXIT
	s.speak(1)
	check(p.echo<=0 and s.earshot(1,0)==0,"distant voice")
	p.pos=Harbor.DUCTS[0][0]
	s.use(p,"duct",0)
	check(p.vent==0,"human enters crawlspace")
	wait_sim(s,230)
	check(p.vent==-1 and p.pos.distance_to(Harbor.DUCTS[0][1])<0.35,"human exits")
	g.pos=Harbor.DUCTS[3][0]
	s.use(g,"duct",6)
	check(g.vent==3,"ghost enters overhead")
	wait_sim(s,170)
	check(g.vent<0 and g.pos==Harbor.DUCTS[3][1],"ghost exits")
	s.start([1,2,3])
	g=s.players[0]
	p=s.players[1]
	p.pos=Vector2(1,-8.4)
	g.pos=Vector2(0,-7.7)
	p.yaw=-PI/2
	wait_sim(s,60)
	check(g.pain==0 and g.hp==100 and s.scores.retreats==0,"flame harmless")
	s.act(1,s.USE)
	check(s.lamps[4].on>0 and g.pain>0,"switch interrupts")
	wait_sim(s,100)
	check(g.hp==100 and not s.protected_at(g.pos) and g.pos!=Harbor.NEST,"retreat")
	g.pos=Vector2(0,-12.55)
	g.yaw=PI
	g.dash=0
	s.act(0,s.POUNCE)
	wait_sim(s,90)
	check(p.hp==100 and g.pain==0 and not s.protected_at(g.pos) and s.scores.retreats==2,"no leap into light")
	wait_sim(s,960)
	check(s.lamps[4].cd>0 and s.lamps[4].on<=0,"blackout")
	g.pos=Vector2(0,-11.55)
	p.pos=Vector2(0,-8.35)
	s.act(0,s.POUNCE)
	wait_sim(s,50)
	check(p.hp==50,"pounce connects")
	wait_sim(s,232)
	g.pos=Vector2(0,-9.1)
	s.act(0,s.POUNCE)
	check(p.hp==0,"down")
	s.players[2].pos=Vector2(0,-7.5)
	s.act(2,s.USE)
	check(p.hp==50 and s.scores.revives==1,"rescue")
	s.start([1,2])
	p=s.players[1]
	for j in 3:
		p.pos=s.items[j*3].approach
		p.yaw=Harbor.yaw_to(s.items[j*3].pos-p.pos)
		s.act(1,s.USE)
		check(p.fuse,"fuse pickup "+str(j))
		p.pos=Vector2(0,2.22)
		p.yaw=0
		s.act(1,s.USE)
		check(s.installed==j+1,"installed")
	p.pos=Harbor.EXIT
	s.act(1,s.USE)
	check(s.result=="escape","exit")
	s.start([1,2])
	s.time=s.ROUND_TIME-0.05
	s.advance(0.06)
	check(s.result=="timeout","timeout")
	s.start([1,0])
	for j in 30*240:
		s.advance(1.0/30)
		s.events.clear()
		if s.result!="":
			break
	print("solo bot vs idle ",s.result," ",s.time," ",s.installed, " pos=",s.players[1].pos)
	check(s.result=="escape","bot can complete alone")
	var max_packet=0
	for k in 8:
		s.start([0,0,0] if k%2==0 else [0,0,0,0])
		s.brains.rng.seed=53+k
		for j in 30*421:
			s.advance(1.0/30)
			s.events.clear()
			if j%20==0:
				max_packet=maxi(max_packet,s.wire_state().size())
			if s.result!="":
				break
		print("seed ",53+k," ",s.result," ",snappedf(s.time,0.1)," s | ",s.installed," | ",s.scores)
		check(s.result!="","ends")
	print("SIM_TEST failures=",failures," max wire bytes=",max_packet)
	quit(1 if failures else 0)
