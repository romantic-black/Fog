extends SceneTree

const Harbor=preload("res://scripts/harbor.gd")
const RoundSim=preload("res://scripts/round.gd")
var failures=0

func check(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	var land=Harbor.new()
	var s=RoundSim.new(land)
	s.start([0,1,2])
	for item in s.items:
		check(not land.blocked(item.pos,s.opened),"free "+str(item))
		var path=land.route(Harbor.EXIT,item.pos)
		check(not path.is_empty() and path[-1].distance_to(item.pos)<0.6,"path "+str(item.pos))
	var p=s.players[1]
	p.pos=Vector2(-10,4)
	p.yaw=PI
	check(s.target(1).get("kind")=="door","target door")
	check(not land.clear(p.pos,Vector2(-10,6),s.opened),"shutter blocks sight")
	check(land.slide(p.pos,Vector2(0,3),s.opened).y<5,"shutter stops sprint")
	s.act(1,s.USE)
	check(s.opened[4] and land.clear(p.pos,Vector2(-10,6),s.opened),"door open")
	p.pos=Vector2(-10,5)
	s.locks[4]=0
	s.act(1,s.USE)
	check(s.opened[4],"no door crush")
	p.pos=Vector2(1.3,15.9)
	p.yaw=0
	s.act(1,s.USE)
	check(p.glass==1,"bottle")
	s.act(1,s.THROW)
	check(p.glass==0 and s.shots.size()==1,"launch")
	for j in 120:
		s.advance(1.0/60)
	check(s.events.any(func(e):return e[0]=="glass"),"break")
	check(s.brains.memory[0].until>s.time,"AI hears glass")
	p.pos=Vector2(2.8,18.8)
	s.players[0].pos=p.pos
	s.advance(0.04)
	check(s.players[0].hp<100,"light")
	s.act(0,s.USE)
	check(s.lamps[5].broken and s.lamps[5].on<=0,"smash")
	s.start([1,2,3])
	p=s.players[1]
	p.pos=Vector2(0,15)
	s.players[0].pos=Vector2(0,14)
	s.act(0,s.STRIKE)
	check(p.hp==50,"strike")
	s.act(0,s.STRIKE)
	check(p.hp==50,"invulnerability")
	for j in 150:
		s.advance(1.0/60)
	s.act(0,s.STRIKE)
	check(p.hp==0 and s.result=="","down")
	s.players[2].pos=Vector2(0,16)
	s.act(2,s.USE)
	check(p.hp==50 and s.scores.revives==1,"rescue")
	check(s.earshot(1,2)>0.5,"near speech")
	s.players[2].pos=Harbor.NEST
	check(s.earshot(1,2)==0,"distant silence")
	for k in 3:
		p.pos=s.items[k*5].pos
		s.act(1,s.USE)
		check(p.fuse,"collect")
		p.pos=Vector2(0,2.1)
		p.yaw=0
		s.act(1,s.USE)
		check(not p.fuse and s.installed==k+1,"delivery")
	p.pos=Harbor.EXIT
	s.act(1,s.USE)
	check(s.result=="escape","gate")
	s.start([1,2])
	p=s.players[1]
	p.pos=Vector2(0,10)
	p.yaw=0
	p.energy=25
	s.act(1,s.DROP)
	check(not p.torch and not p.lit,"drop torch")
	s.act(1,s.USE)
	check(p.torch and p.lit and p.energy==25,"recover same flashlight charge")
	p.pos=Vector2(-2.2,4.5)
	s.act(1,s.USE)
	check(p.energy==90,"battery charge")
	p.pos=Harbor.SWITCHES[2]
	s.act(1,s.USE)
	check(s.lamps[2].on==14,"switch on")
	for j in 850:
		s.advance(1.0/60)
	check(s.lamps[2].cd>16 and s.lamps[2].on==0,"lamp expiration")
	s.act(1,s.USE)
	check(s.lamps[2].on==0,"lamp cooldown blocks reuse")
	s.act(1,s.FLASH)
	check(not p.lit,"isolate street light from torch")
	s.players[0].pos=Harbor.SWITCHES[2]
	s.act(0,s.USE)
	check(s.lamps[2].broken,"lamp broken")
	for j in 1921:
		s.advance(1.0/60)
	check(not s.lamps[2].broken,"repair")
	s.act(1,s.USE)
	for j in 244:
		s.advance(1.0/60)
	check(s.players[0].stun>0,"burn out")
	for j in 430:
		s.advance(1.0/60)
	check(s.players[0].hp==100 and s.players[0].pos==Harbor.NEST,"ghost returns")
	var other=RoundSim.new(land)
	other.start([1,2])
	other.read_wire(s.wire_state())
	check(other.players[1].energy==p.energy and other.opened==s.opened and other.items.size()==s.items.size(),"wire round trip")
	s.time=s.ROUND_TIME-0.05
	s.advance(0.06)
	check(s.result=="timeout","clock expires")
	s.start([1,0])
	for j in 30*160:
		s.advance(1.0/30)
		s.events.clear()
		if s.result!="":
			break
	print("solo bot vs idle: ", s.result, " ",s.time," ",s.installed, " pos=",s.players[1].pos)
	check(s.result=="escape","bot can complete alone")
	var max_packet=0
	for k in 12:
		s.start([0,0,0] if k%2==0 else [0,0,0,0])
		s.brains.rng.seed=53+k
		for j in 30*301:
			s.advance(1.0/30)
			if j%15==0:
				max_packet=maxi(max_packet,s.wire_state().size())
			s.events.clear()
			if s.result!="":
				break
		print("bots seed ",53+k," ",s.result, " ",snappedf(s.time,0.1)," s | ",s.installed, " | ",s.scores)
		check(s.result!="","match ends")
	print("SIM_TEST failures=",failures," max wire bytes=",max_packet)
	quit(1 if failures else 0)
