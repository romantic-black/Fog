extends Node

# Capture only on request. 20 ms, mono signed PCM16 at 16 kHz (~32 kB/s).
const Harbor=preload("res://scripts/harbor.gd")
const RATE=16000
const SAMPLES=320
const BYTES=SAMPLES*2
signal packet(data:PackedByteArray)
var mic:AudioStreamPlayer
var capture:AudioEffectCapture
var sinks={}
var enabled=false
var muted=false
var peak=0.0
var heard=0

func _ready():
	var bus=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus,"PTT")
	AudioServer.set_bus_mute(bus,true)
	capture=AudioEffectCapture.new()
	capture.buffer_length=0.16
	AudioServer.add_bus_effect(bus,capture)
	mic=AudioStreamPlayer.new()
	add_child(mic)
	mic.bus="PTT"
	mic.stream=AudioStreamMicrophone.new()

func transmit(key_down:bool):
	if key_down!=enabled:
		enabled=key_down
		peak=0
		capture.clear_buffer()
		if enabled:
			mic.play()
		else:
			mic.stop()
	if not enabled:
		return
	var span=roundi(AudioServer.get_mix_rate()*0.02)
	while capture.get_frames_available()>=span:
		var block=capture.get_buffer(span)
		var data=encode(block)
		if peak>0.008:
			packet.emit(data)

func encode(block:PackedVector2Array) -> PackedByteArray:
	var data=PackedByteArray()
	data.resize(BYTES)
	peak=0.0
	for j in SAMPLES:
		var frame=block[int(j*block.size()/float(SAMPLES))]
		var v=clampf((frame.x+frame.y)*0.9,-1,1)
		peak=maxf(peak,absf(v))
		data.encode_s16(2*j,int(v*32767))
	return data

func receive(id:int,pos:Vector2,amount:float,data:PackedByteArray):
	if muted or amount<=0 or data.size()!=BYTES:
		return
	if not sinks.has(id):
		var src=AudioStreamPlayer3D.new()
		var gen=AudioStreamGenerator.new()
		gen.mix_rate=RATE
		gen.buffer_length=0.22
		src.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		src.stream=gen
		src.panning_strength=1.35
		add_child(src)
		src.play()
		sinks[id]=src
	var speaker:AudioStreamPlayer3D=sinks[id]
	speaker.position=Harbor.xyz(pos,1.53)
	speaker.volume_db=linear_to_db(maxf(0.001,amount))
	var playback=speaker.get_stream_playback()
	if playback==null or not playback.can_push_buffer(SAMPLES):
		return
	var frames=PackedVector2Array()
	frames.resize(SAMPLES)
	for j in SAMPLES:
		frames[j]=Vector2.ONE*(data.decode_s16(2*j)/32768.0)
	playback.push_buffer(frames)
	heard+=1

func reset():
	transmit(false)
	for src in sinks.values():
		src.stop()
		src.queue_free()
	sinks.clear()
	heard=0
