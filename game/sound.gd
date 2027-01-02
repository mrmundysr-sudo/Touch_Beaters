extends Node
# Short mono buffers are made once. The exhaust note follows throttle and shifts.
var clips = {}
var voices = []
var motor
var tires
var song
var cursor = 0
var enabled = true
var music_on = true
var rng = RandomNumberGenerator.new()
const RATE = 22050

func player(stream,db):
	var p = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p

func _ready():
	rng.seed = 42
	for name in ["engine","tires","hit","tap","boost","pickup","beep","start","finish","buy","thump","blast","pass","chain","uplink"]:
		clips[name] = make_sample(name)
	for i in 7: voices.append(player(null,-10))
	motor = player(clips.engine,-80)
	tires = player(clips.tires,-80)
	var music = load("res://audio/clay.ogg")
	music.loop = true
	song = player(music,-11)

func make_sample(id):
	var durations = {"engine":1.0,"tires":1.0,"hit":0.32,"tap":0.073,"boost":0.65,"pickup":0.29,"beep":0.17,"start":0.41,"finish":0.78,"buy":0.34,"thump":0.25,"pass":0.24,"chain":0.32}
	var raw = PackedByteArray()
	durations["blast"]=0.72
	durations["uplink"]=1.20
	var count = int(RATE*durations[id])
	raw.resize(count*2)
	var low = 0.0
	for i in count:
		var t = float(i)/RATE
		var u = float(i)/count
		var n = rng.randf_range(-1,1)
		low += (n-low)*0.23
		var value = 0.0
		var wave = t*TAU
		match id:
			"uplink":
				# Two acquisition chirps and a falling whistle with an exhaust tail.
				var ping=sin(wave*1350)*0.50 if u<0.19 and fmod(u,0.10)<0.045 else 0.0
				value=ping+(sin(wave*(1150-485*u))*0.25+low*1.15)*u
			"blast":
				value = sin(wave*(105-66*u))*0.72*exp(-u*4.6)+low*1.6*exp(-u*3.8)+n*0.64*exp(-u*15)
				if u>0.14:value+=low*0.44*exp(-(u-0.14)*6.0)
			"engine":
				var exhaust = wave*49+0.19*sin(wave*7)+0.12*sin(wave*15)
				value = (0.42*sin(exhaust*2)+0.2*sin(exhaust*3)+0.17*sin(exhaust*4)+0.10*sin(exhaust*7)+low*0.38)*(0.84+0.14*sin(wave*24))
			"tires": value = low*0.83+0.15*sin(wave*692+3*sin(wave*5))+0.05*n
			"hit": value = (low*1.2+0.3*n)*exp(-u*6)+sin(wave*(145-92*u))*0.74*exp(-u*8)+0.19*(sin(wave*614)+sin(wave*817))*exp(-u*5)
			"thump": value = (low+0.85*sin(wave*(115-72*u)))*exp(-u*7)
			"tap": value = (sin(wave*(560-220*u))*0.63+0.33*n)*exp(-u*5)
			"boost": value = (1.35*low+0.18*n+0.2*sin(wave*(98+150*u)))*pow(1-u,1.4)
			"pickup": value = 0.66*sin(wave*(880 if u<0.32 else 1320))*pow(1-u,1.6)
			"beep","start": value = (0.59*sin(wave*(970 if id=="start" else 462))+0.18*sin(wave*(1940 if id=="start" else 924)))*minf(1,6*(1-u))
			"finish": value = 0.62*sin(wave*[440,550,660,880][mini(3,int(u*5))])*minf(1,2*(1-u))
			"buy": value = (0.38*sin(790*wave)+0.35*sin(1320*wave)+low)*exp(-u*4)
			"pass": value = (0.55*sin(wave*(640+220*u))+0.28*sin(wave*1040))*exp(-u*5.2)
			"chain": value = (0.5*sin(wave*(480+360*u))+0.34*sin(wave*(760+180*u)))*pow(1.0-u,1.15)
		if id not in ["engine","tires"]: value *= minf(1,i/32.0)
		raw.encode_s16(i*2,int(clampf(value,-1,1)*31500))
	var sample = AudioStreamWAV.new()
	sample.mix_rate = RATE
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.data = raw
	if id in ["engine","tires"]:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_end = count
	return sample

func play(id,db:=-9.0,pitch:=1.0):
	if DisplayServer.get_name()=="headless":return
	if not enabled: return
	var p = voices[cursor]
	p.stream = clips[id]
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()
	cursor = (cursor+1)%voices.size()

func mix(c, driving, menu, dt):
	if DisplayServer.get_name()=="headless":return
	if music_on and not song.playing: song.play()
	if not music_on and song.playing: song.stop()
	song.volume_db = move_toward(song.volume_db, -12.0 if menu else (-22.0 if driving else -29.0),dt*20)
	if not driving or not enabled or not c:
		motor.stop()
		tires.stop()
		return
	if not motor.playing: motor.play()
	if not tires.playing: tires.play()
	var rpm = c.v.length()/c.speed
	var gear = floorf(minf(rpm,1.19)*2.5)
	var rev = (0.75+1.7*rpm-gear*0.3+0.22*int(c.air>0))*c.model.pitch
	motor.pitch_scale = lerpf(motor.pitch_scale,rev,minf(1,dt*8))
	motor.volume_db = -18.0+rpm*4
	tires.volume_db = lerpf(tires.volume_db,-20.0 if c.air<=0 and c.skid>48 else -58.0,minf(1,dt*11))
	tires.pitch_scale = 0.86+0.25*rpm

func _exit_tree():
	for sound in get_children():
		sound.stop()
		sound.stream=null
