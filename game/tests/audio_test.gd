extends SceneTree

const Radio=preload("res://scripts/radio.gd")
var count=0
var valid=true
var radio=Radio.new()

func _initialize():
	call_deferred("_run")

func _run():
	root.add_child(radio)
	# Feed short test noise into the same muted capture bus used by the mic.
	var source=AudioStreamWAV.new()
	source.mix_rate=48000
	source.format=AudioStreamWAV.FORMAT_16_BITS
	source.loop_mode=AudioStreamWAV.LOOP_FORWARD
	source.loop_end=12000
	var test_bytes=PackedByteArray()
	test_bytes.resize(24000)
	for j in 12000:
		test_bytes.encode_s16(j*2,randi_range(-2700,2700))
	source.data=test_bytes
	radio.mic.stream=source
	radio.packet.connect(func(bytes):
		valid=valid and bytes.size()==640
		count+=1
		radio.receive(1,Vector2(1,-1),0.35,bytes))
	var start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<650:
		radio.transmit(true)
		await process_frame
	radio.transmit(false)
	var end_count=count
	await create_timer(0.1).timeout
	radio.transmit(false)
	print("AUDIO packets=",count," queued=",radio.heard," closed=",not radio.enabled)
	var ok=valid and count>6 and radio.heard>6 and count==end_count and not radio.mic.playing
	radio.reset()
	await create_timer(0.26).timeout
	quit(0 if ok else 1)
