extends Node

const Harbor=preload("res://scripts/harbor.gd")
const RATE=22050
const DURATIONS={"rain":2.2,"step":0.27,"wood":0.28,"drag":0.46,"door":0.82,"click":0.09,
	"switch":0.31,"toss":0.29,"pickup":0.15,"glass":0.83,"smash":0.97,"knock":0.43,
	"hit":0.42,"miss":0.4,"shriek":1.22,"relay":1.1,"rescue":0.43}
var clips={}
var rain:AudioStreamPlayer
var pool=[]
var cursor=0
var muted=false

func setup():
	var rng=RandomNumberGenerator.new()
	rng.seed=100
	for k in DURATIONS:
		clips[k]=_render(k,DURATIONS[k],rng)
	rain=AudioStreamPlayer.new()
	add_child(rain)
	rain.stream=clips.rain
	rain.volume_db=-19
	rain.play()
	for j in 28:
		var source=AudioStreamPlayer3D.new()
		source.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		source.panning_strength=1.45
		add_child(source)
		pool.append(source)

func update_room(indoor:bool):
	rain.volume_db=-65 if muted else (-26 if indoor else -18)

func emit(e:Array,s,slot:int):
	if muted or not clips.has(e[0]):
		return
	var kind:String=e[0]
	var pos:Vector2=e[1]
	var listener=s.players[slot]
	var distance:float=listener.pos.distance_to(pos)
	var clear_path=s.land.clear(listener.pos,pos,s.opened)
	var radius:float=e[3]*(1.4 if slot==0 else 1.0)*(1.0 if clear_path else 0.63)
	if distance>radius:
		return
	var vol=clampf(1.0-distance/maxf(0.1,radius),0.002,1)
	if not clear_path:
		vol*=0.54
	var src:AudioStreamPlayer3D=pool[cursor]
	cursor=(cursor+1)%pool.size()
	src.stop()
	src.stream=clips[kind]
	src.position=Harbor.xyz(pos,0.2 if kind in ["glass","step","wood","drag"] else 1.38)
	src.pitch_scale=randf_range(0.92,1.08)
	src.attenuation_filter_cutoff_hz=17500 if clear_path else 1300
	src.volume_db=linear_to_db(vol)-1.5
	if e[2]==slot and kind in ["wood","drag","step"]:
		src.volume_db-=6
	src.play()

# Noise envelopes, impacts and voice-like air turbulence. No sample files.
func _render(kind:String,length:float,rng:RandomNumberGenerator) -> AudioStreamWAV:
	var stream=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var n=int(length*RATE)
	var data=PackedByteArray()
	data.resize(2*n)
	var lp=0.0
	var deep=0.0
	var last=0.0
	var ring=0.0
	for j in n:
		var t=float(j)/RATE
		var f=t/length
		var r=rng.randf_range(-1,1)
		lp=lerpf(lp,r,0.18)
		deep=lerpf(deep,lp,0.036)
		var value=0.0
		match kind:
			"rain":
				value=0.5*lp+0.6*deep+0.105*r
				if r>0.998:
					ring=0.1
				ring*=0.86
				value+=ring*r
			"step","wood","drag":
				var slam=exp(-22*t)+0.38*exp(-29*absf(t-0.087))
				var hard=(kind=="wood")
				var scuff=(kind=="drag")
				value=(deep*2.4+lp*0.53+(0.32 if hard else 0.19)*sin(t*(960 if hard else 467)*exp(-2.3*t)))*slam
				value+=sin(f*PI)*(lp*0.44+r*0.17 if scuff else r*0.036)
			"glass","smash":
				var shard=absf(sin(72*t+sin(183*t)))**7
				value=(0.39*(r-last)+0.29*sin(t*15233+1.5*sin(t*4228)))*(shard+0.32)*exp(-4*f)
				value+=deep*exp(-9*f)*(3.7 if kind=="smash" else 1.5)
			"shriek":
				var phase=t*(2640-1235*f)+4*sin(t*73)+lp
				value=(sin(phase)*0.21+sin(phase*1.026)*0.16+sin(phase*0.494)*0.22+lp*0.56)*pow(sin(PI*f),0.65)
			"door","relay":
				var clank=exp(-23*t)+exp(-39*absf(t-length*0.76))
				value=(lp+2.65*deep+0.35*sin(724*t))*clank+sin(PI*f)*(lp*0.38+deep*1.04)*(0.73+0.26*sin(t*92))
			"click","switch","pickup":
				value=(0.68*r+lp+sin(2737*t)*0.13)*(exp(-87*t)+0.6*exp(-110*absf(t-0.045)))
			"toss","miss","rescue":
				value=(2.45*deep+0.44*lp)*sin(PI*f)**2
			"hit","knock":
				var amp=exp(-24*t)+(0.71*exp(-35*absf(t-0.17)) if kind=="knock" else 0.0)
				value=(3*deep+0.66*lp+0.43*sin(900*t*exp(-2*t)))*amp
		last=r
		if kind!="rain":
			value*=minf(1,t*550)*minf(1,(length-t)*120)
		data.encode_s16(j*2,int(clampf(value,-1,1)*30000))
	stream.data=data
	if kind=="rain":
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=n
	return stream

func stop_all():
	rain.stop()
	for src in pool:
		src.stop()
