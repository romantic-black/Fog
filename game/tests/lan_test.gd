extends SceneTree

const Harbor=preload("res://scripts/harbor.gd")
const Sim=preload("res://scripts/round.gd")
const Session=preload("res://scripts/session.gd")
const Radio=preload("res://scripts/radio.gd")
var net=Session.new()
var voice=Radio.new()
var s=Sim.new(Harbor.new())
var server=false
var stage=0
var since=0
var data=PackedByteArray()
var began=0
var near_count=0
var full=false
var peak_bytes=0

func _initialize():
	call_deferred("_run_test")

func _run_test():
	server=OS.get_cmdline_user_args().has("--server")
	full=OS.get_cmdline_user_args().has("--full")
	root.add_child(net)
	root.add_child(voice)
	net.setup(s,voice)
	var samples=PackedVector2Array()
	samples.resize(960)
	for j in 960:
		samples[j]=Vector2.ONE*randf_range(-0.08,0.08)
	data=voice.encode(samples)
	since=Time.get_ticks_msec()
	var err=net.host() if server else net.join("127.0.0.1")
	print("START ", "host" if server else "guest"," err ",err)
	if err!=OK:
		quit(1)
	net.left.connect(func(reason):print("LEFT ",reason);quit(2))

func _physics_process(dt):
	if since==0:
		return false
	if Time.get_ticks_msec()-since>18000:
		printerr("TIMEOUT stage=",stage," active=",net.active," players=",s.players," voice=",voice.heard)
		quit(3)
		return false
	net.step(dt)
	if full:
		_full_room()
		return false
	if server:
		if stage==0 and net.roster.size()==2:
			net.start_match()
			print("HOST started ",net.roster)
			s.players[1].pos=Vector2(1.3,16.8)
			s.players[2].pos=Vector2(1.06,16.58)
			began=Time.get_ticks_msec()
			stage=1
		if stage==1 and s.players[2].glass==1 and voice.heard>=2:
			print("HOST pickup and nearby voice OK ",voice.heard)
			s.players[1].pos=Vector2(0,-15)
			stage=2
		if stage==2 and s.time>1.4:
			near_count=voice.heard
			stage=3
		if stage==3 and s.time>2.4:
			if voice.heard!=near_count:
				quit(4)
				return false
			print("HOST far voice blocked OK")
			s.players[1].pos=Vector2(0,16.3)
			stage=4
		if stage==4:
			net._outgoing_voice(data)
			if s.scores.throws>0:
				print("HOST throw replicated OK")
				stage=5
		if stage==5 and s.time>3.2:
			s.finish("escape")
			stage=6
		if stage==6 and net.finish_sent and s.time>=3.2:
			net.lobby()
			stage=7
		if stage==7 and net.hunter>1:
			net.crew_size=1
			net.start_match()
			s.players[0].pos=Vector2(-10,2.65)
			s.players[1].pos=Vector2(-10,6.75)
			s.players[1].move=Vector2.RIGHT
			stage=8
		if stage==8 and s.time<0.42:
			s.players[1].move=Vector2.RIGHT
		elif stage==8 and s.time<1.07:
			s.players[1].move=Vector2.LEFT
			s.players[1].keys=s.SNEAK
		elif stage==8 and s.time<1.62:
			s.players[1].move=Vector2.ZERO
			net._outgoing_voice(data)
		elif stage==8 and s.time<1.9:
			s.players[0].pos=Vector2(0,-17)
			s.players[1].pos=Vector2(0,-15.15)
		if stage==8 and s.players[1].hp==50:
			print("HOST second round ghost hit OK")
			stage=9
		if stage==9 and net.roster.size()==1 and s.players[0].owner==0:
			print("HOST disconnect takeover OK")
			net.disconnect_room()
			quit()
	else:
		if not net.active:
			if stage==3 and net.roster.size()>0:
				net.toggle_role()
				stage=4
			return false
		if stage>=4:
			if net.slot!=0 or net.match_id!=2:
				quit(6)
				return false
			net.input_frame(Vector2.ZERO,PI,0,0)
			if stage==4 and s.players[1].echo>0 and not s.land.clear(s.players[0].pos,s.players[1].pos,s.opened):
				print("GUEST through-wall footfall imprint OK")
				stage=5
			if stage==5 and s.time>0.64 and s.players[1].keys==s.SNEAK and s.players[1].echo<=0:
				print("GUEST crouch hides imprint OK")
				stage=6
			if stage==6 and voice.heard>0 and s.players[1].echo>0:
				print("GUEST through-wall speech imprint OK")
				stage=7
			if stage==7 and s.time>1.95:
				net.action(s.POUNCE,PI,0)
				stage=8
			if stage==8 and s.players[1].hp==50:
				print("GUEST hunter switch, attack and damage OK")
				net.disconnect_room()
				quit()
			return false
		if net.slot!=2:
			quit(5)
			return false
		net.input_frame(Vector2.ZERO,0,0,0)
		if stage==0 and s.tick>4:
			net.action(s.USE,0,0)
			stage=1
		if stage==1 and s.players[2].glass==1:
			net._outgoing_voice(data)
			if voice.heard>1:
				print("GUEST pickup and nearby voice OK")
				net.action(s.THROW,0,0)
				stage=2
		if stage==2 and s.scores.throws>0:
			print("GUEST state OK")
			stage=3
	return false

func _full_room():
	if server:
		if stage==0 and net.roster.size()==5:
			net.start_match()
			for p in s.players:
				if p.id>0:
					p.glass=1
			net.action(s.THROW,0,0)
			stage=1
		if stage==1:
			peak_bytes=maxi(peak_bytes,s.wire_state().size())
			if s.time>1.4 and s.scores.throws==4 and s.players[0].dash>0:
				print("HOST 5 seats, 4 throws, dash OK. Max bytes ",peak_bytes)
				s.finish("timeout")
				stage=2
		if stage==2 and net.roster.size()==1 and net.finish_sent:
			net.disconnect_room()
			quit()
	elif net.active:
		if stage==0 and s.tick>3:
			if s.players.size()!=5 or s.players.any(func(p):return p.owner==0):
				quit(7)
				return
			net.action(s.POUNCE if net.slot==0 else s.THROW,PI if net.slot==0 else 0.0,0.0)
			stage=1
		if stage==1 and net.finish_sent and s.result=="timeout" and s.scores.throws==4 and s.players[0].dash>0:
			print("GUEST state OK, final result received, slot ",net.slot)
			net.disconnect_room()
			quit()
