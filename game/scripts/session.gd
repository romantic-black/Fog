extends Node

# Room owner runs the only authoritative simulation. Peers submit controls
# and discrete actions, never positions, inventory changes or hit claims.
const PORT=24717
const RoundSim=preload("res://scripts/round.gd")
const Voice=preload("res://scripts/radio.gd")
signal changed
signal began
signal cue(e:Array)
signal ended
signal left(reason:String)
var s
var voice
var roster:Array=[]
var hunter=0
var crew_size=2
var net=false
var server=false
var connecting=false
var active=false
var slot=1
var match_id=0
var timer=0.0
var timeout=0.0
var finish_sent=false
var budget={}
var last_input={}

func setup(sim,radio):
	s=sim
	voice=radio
	multiplayer.peer_connected.connect(_peer_joined)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.server_disconnected.connect(_lost)
	multiplayer.connection_failed.connect(_lost)
	multiplayer.connected_to_server.connect(_connected)
	voice.packet.connect(_outgoing_voice)

func disconnect_room():
	voice.reset()
	if net:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	net=false
	server=false
	connecting=false
	active=false
	timeout=0
	roster=[]
	budget.clear()
	last_input.clear()

func host() -> Error:
	disconnect_room()
	# Only the host exchanges RPCs with clients. No client-to-client relay.
	multiplayer.server_relay=false
	var peer=ENetMultiplayerPeer.new()
	var err=peer.create_server(PORT,4,4)
	if err!=OK:
		return err
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer=peer
	net=true
	server=true
	roster=[1]
	hunter=0
	crew_size=2
	changed.emit()
	return OK

func join(address:String) -> Error:
	disconnect_room()
	address=address.strip_edges()
	if address=="localhost":
		address="127.0.0.1"
	if not address.is_valid_ip_address():
		return ERR_INVALID_PARAMETER
	var peer=ENetMultiplayerPeer.new()
	var err=peer.create_client(address,PORT,4)
	if err!=OK:
		return err
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer=peer
	net=true
	connecting=true
	timeout=8.0
	return OK

func _connected():
	if connecting:
		timeout=5.0

func _peer_joined(id:int):
	if not server:
		return
	if active or roster.size()>=5:
		_reject.rpc_id(id)
		return
	roster.append(id)
	if roster.size()==5 and hunter==0:
		hunter=id
	_sync_room()

func _peer_left(id:int):
	if not server:
		return
	roster.erase(id)
	if hunter==id:
		hunter=0
	if active:
		var index=_controlled_by(id)
		if index>=0:
			var p=s.players[index]
			p.owner=0
			p.talk=0.0
			s.event("note",p.pos,-1,0,"takeover")
	else:
		_sync_room()

func _lost():
	if net and not server:
		disconnect_room()
		left.emit("lost")

@rpc("authority","call_remote","reliable")
func _reject():
	disconnect_room()
	left.emit("busy")

func _sync_room():
	crew_size=clampi(crew_size,roster.size()-(1 if hunter!=0 else 0),4)
	_roster.rpc(roster,hunter,crew_size)
	changed.emit()

@rpc("authority","call_remote","reliable")
func _roster(ids:Array,g:int,count:int):
	roster=ids
	hunter=g
	crew_size=count
	connecting=false
	timeout=0
	active=false
	voice.reset()
	changed.emit()

func toggle_role():
	if server:
		_change_role(1)
	elif net and not connecting:
		_request_role.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func _request_role():
	if server:
		_change_role(multiplayer.get_remote_sender_id())

func _change_role(id:int):
	if active or not roster.has(id):
		return
	if hunter==id and roster.size()<5:
		hunter=0
	elif hunter==0:
		hunter=id
	_sync_room()

func cycle_crew():
	if server and not active:
		var least=maxi(1,roster.size()-(1 if hunter!=0 else 0))
		crew_size=least if crew_size==4 else crew_size+1
		_sync_room()

func start_match():
	if not server or active:
		return
	var owners=[hunter]
	for id in roster:
		if id!=hunter:
			owners.append(id)
	while owners.size()<crew_size+1:
		owners.append(0)
	match_id+=1
	_begin.rpc(owners,match_id)
	_init_round(owners,false)

func solo(ghost:bool,count:int,safe:bool=false):
	disconnect_room()
	var owners=[1 if ghost else 0]
	for i in count:
		owners.append(1 if i==0 and not ghost else 0)
	server=true
	_init_round(owners,safe)

@rpc("authority","call_remote","reliable")
func _begin(owners:Array,seq:int):
	match_id=seq
	_init_round(owners,false)

func _init_round(owners:Array,safe:bool):
	voice.reset()
	slot=owners.find(multiplayer.get_unique_id())
	if slot<0:
		return
	s.start(owners,safe)
	active=true
	finish_sent=false
	timer=0
	budget.clear()
	last_input.clear()
	began.emit()

func lobby():
	if server and net:
		active=false
		voice.reset()
		_sync_room()

func _controlled_by(id:int) -> int:
	if id<=0:
		return -1
	for p in s.players:
		if p.owner==id:
			return p.id
	return -1

func _allow(key:int,period:int) -> bool:
	var now=Time.get_ticks_msec()
	if now<budget.get(key,0):
		return false
	budget[key]=now+period
	return true

func input_frame(axis:Vector2,yaw:float,pitch:float,keys:int):
	if not active:
		return
	s.set_input(slot,axis,yaw,pitch,keys)
	if not server and _allow(-1,15):
		_drive.rpc_id(1,match_id,axis,yaw,pitch,keys)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _drive(seq:int,axis:Vector2,yaw:float,pitch:float,keys:int):
	if not server or not active or seq!=match_id:
		return
	var index=_controlled_by(multiplayer.get_remote_sender_id())
	if index>=0:
		s.set_input(index,axis,yaw,pitch,keys)
		last_input[index]=s.time

func action(a:int,yaw:float,pitch:float):
	if not active:
		return
	if server:
		_do(slot,a,yaw,pitch)
	else:
		_action.rpc_id(1,match_id,a,yaw,pitch)

func _do(index:int,a:int,yaw:float,pitch:float):
	if index<0 or not is_finite(yaw) or not is_finite(pitch):
		return
	var p=s.players[index]
	s.set_input(index,p.move,yaw,pitch,p.keys)
	s.act(index,a)

@rpc("any_peer","call_remote","reliable")
func _action(seq:int,a:int,yaw:float,pitch:float):
	if server and active and seq==match_id:
		var index=_controlled_by(multiplayer.get_remote_sender_id())
		if index>=0 and _allow(index+10,45):
			_do(index,a,yaw,pitch)

func step(dt:float):
	if connecting:
		timeout-=dt
		if timeout<=0:
			_lost()
	if not server or not active or finish_sent:
		return
	for p in s.players:
		if p.owner>1 and s.time-last_input.get(p.id,0.0)>0.4:
			p.move=Vector2.ZERO
	s.advance(dt)
	for e in s.events:
		cue.emit(e)
	if net and not s.events.is_empty():
		_sounds.rpc(match_id,s.events)
	s.events.clear()
	timer-=dt
	if s.result!="":
		finish_sent=true
		if net:
			_end.rpc(match_id,s.snapshot())
		voice.reset()
		ended.emit()
	elif net and timer<=0:
		timer=0.05
		_sync.rpc(match_id,s.wire_state())

@rpc("authority","call_remote","unreliable_ordered",1)
func _sync(seq:int,state:PackedByteArray):
	if active and seq==match_id and not finish_sent:
		s.read_wire(state)

@rpc("authority","call_remote","reliable")
func _sounds(seq:int,events:Array):
	if active and seq==match_id:
		for e in events:
			cue.emit(e)

@rpc("authority","call_remote","reliable")
func _end(seq:int,state:Array):
	if active and seq==match_id:
		finish_sent=true
		s.accept(state)
		voice.reset()
		ended.emit()

func _outgoing_voice(data:PackedByteArray):
	if not active or not net:
		return
	if server:
		_route_voice(slot,data)
	else:
		_voice_up.rpc_id(1,match_id,data)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _voice_up(seq:int,data:PackedByteArray):
	if server and active and seq==match_id and data.size()==Voice.BYTES:
		var index=_controlled_by(multiplayer.get_remote_sender_id())
		if index>=0:
			_route_voice(index,data)

func _route_voice(index:int,data:PackedByteArray):
	if not s.can_talk(index):
		return
	s.speak(index)
	for p in s.players:
		if p.owner<=0 or p.id==index or p.stun>0:
			continue
		var gain:float=s.earshot(index,p.id)
		if gain>0:
			if p.id==slot:
				voice.receive(index,s.players[index].pos,gain,data)
			else:
				_voice_down.rpc_id(p.owner,match_id,index,gain,data)

@rpc("authority","call_remote","unreliable_ordered",2)
func _voice_down(seq:int,index:int,gain:float,data:PackedByteArray):
	if active and seq==match_id:
		voice.receive(index,s.players[index].pos,gain,data)
