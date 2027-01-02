extends RefCounted

const Armor = preload("res://game/armor.gd")
const Road = preload("res://game/road.gd")
const LAP_COUNT = 3
const TIMESTEP = 1.0/60
const PLAYER = 0
const POINTS = [10,7,5,3,1]
const BOMB_LIMIT = 99
const BLAST_RADIUS = 176.0
const STUN_TIME = 1.2
const BLAST_DELAY = 4.5
const MISSILE_LIMIT = 3
const FLIGHT_TICKS = 72
const BOUNTY = 100
const CUP_PRIZE = 350
const PURSES = [95,62,40,26,16]
var missiles = 0
var lock_id = -1
var flight = 0
var struck = false
var hot_streak = false
var local_grid = false
var race_purse = 0
var stunt_pay = 0
var bombs = 0
var drops = []
var blast_wait = 0.0
var blast_count = 0
var rival_blasts=0
var steel_dirty=false
var blast_center = Vector2.ZERO
var drop_rng = RandomNumberGenerator.new()
var road
var cars = []
var player
var cans = []
var events = []
var time := 0.0
var laps := LAP_COUNT
var finished = []
var results = []
var complete := false
var rng = RandomNumberGenerator.new()
var difficulty : int
var assist : bool
var solo : bool
var recording := PackedVector3Array()
var ticks := 0
var best := INF
var lap_start := 0.0
var coins := 0
var overtakes := 0
var rank := 1

func _init(track: Dictionary, roster:Array, upgrades:Array, settings:Dictionary, time_trial:=false, race_seed:=0):
	road = Road.new(track)
	difficulty = clampi(int(settings.difficulty),0,2)
	assist = settings.assist
	hot_streak = not time_trial and difficulty>0 and int(settings.get("streak",0))>=3
	solo = time_trial
	# Local keeps one front runner while learning. Three wins and a 60%
	# career record bring out the full competitive grid. Freeze it at green.
	local_grid=difficulty==1 and not hot_streak and not veteran(settings)
	laps = 1 if solo else LAP_COUNT
	rng.seed = race_seed
	# The player starts on row two with a guaranteed clear lane to the line.
	var grid = [[-68,0],[-15,-27],[-15,27],[-109,-31],[-109,31]]
	if roster.size()==2 and not solo:grid=[[-26,-22],[-26,22]]
	for i in range(1 if solo else mini(grid.size(),roster.size())):
		var model = roster[i]
		var s = float(grid[i][0]) if not solo else -12.0
		var side = float(grid[i][1])
		var tune = upgrades if i==0 else [0,0,0]
		# Used parts, unfixed faults and driver perks. A stock car has none of these.
		var mods = model.get("mods",{})
		var p = road.pos(s,side)
		var car = {
			"id":i, "model":model, "p":p, "v":Vector2.ZERO, "rot":road.tangent(s).angle(),
			"speed":maxf(178.0,205.0+model.speed*5.4+float(tune[0])*5.0+mods.get("speed",0.0)),
			"grip":clampf(model.bite+float(tune[1])*0.85+mods.get("grip",0.0),1.5,15.0),
			"mass":maxf(0.6,0.7+model.mass*0.076+float(tune[2])*0.06+mods.get("mass",0.0)),
			"launch":clampf(1.0+mods.get("launch",0.0),0.55,1.6),"burst":clampf(0.70+mods.get("nitro",0.0),0.45,1.15),
			"land":maxf(0.08,0.36+mods.get("land",0.0)),"wade":clampf(mods.get("mud",0.0),0.0,1.0),
			"contact":mods.get("hit",1.0),"slip":mods.get("drift",1.0),
			"plate":model.get("plate",{}),"wear":mods.get("wear",1.0),"recover":mods.get("recover",1.0),
			"payload":0,"fuse":0.0,"reload":0.0,"grace":0.0,"blasted":0,"blocked":0.0,
			"s":s,"lane":side, "lap":0, "finish":-1.0, "boost":1.0,"nitro":0.0,
			"air":0.0, "hang":0.0, "z":0.0, "skid":0.0, "turn":0.0, "slide":0.0,
			"cross_hits":0,"landings":0,"shots":0,"mud":false, "hit":0.0, "dents":0, "hits":0, "jumps":0, "bottles":0,
			"max_s":s, "stuck":0.0, "safe":0.0, "cool":0.0, "wrong":0.0, "stun":0.0,
			"choice":side,"think":rng.randf_range(0.6,1.6), "phase":rng.randf_range(0,TAU),
			"attack":rng.randf_range(2.0,4.8), "pace":rng.randf_range(0.95,1.04),
		}
		# The first row gets a shot at a holeshot, paid with the same
		# starting bonus the player earns by tapping on gold.
		if i>0 and difficulty>0:
			if i==1 or (difficulty==2 and i!=4):car.boost+=1.0
			car.pace=lerpf(car.pace,1.02,0.5)
			# Better fields bring tuned cars. Match a fraction of the driver's
			# build at the green flag. Nobody changes engines mid-race.
			var prepared=maxf(0,player_build(roster[0],upgrades))
			var works=[0.0,0.50,0.72][difficulty]
			car.speed+=prepared*works
			if hot_streak:
				car.speed+=6
				car.grip=minf(car.grip+0.50,15.0)
			car.launch+=[0,0.10,0.18][difficulty]
		cars.append(car)
	for a in track.cans:
		cans.append({"s":a[0]*road.length,"lane":a[1],"pos":road.pos(a[0]*road.length,a[1]),"respawn":0.0})
	player = cars[0]
	rank = 1 if solo else mini(3,cars.size())
	bombs = clampi(int(settings.get("bombs",0)),0,BOMB_LIMIT)
	if not solo:
		missiles = clampi(int(settings.get("missiles",0)),0,MISSILE_LIMIT)
		# Keep pickup randomness independent of AI lanes and throttle.
		drop_rng.seed = race_seed ^ 92671
		for i in 2:
			drops.append({"pos":Vector2.ZERO,"wait":0.0,"life":0.0,"s":0.0,"lane":0.0})
			place_drop(i)

static func veteran(settings):
	var wins=int(settings.get("wins",0))
	return wins>=3 and wins*5>=int(settings.get("starts",0))*3

func player_build(model,levels):
	var mods=model.get("mods",{})
	return clampf(levels[0]*5+mods.get("speed",0.0)+levels[1]*1.5+mods.get("grip",0.0)*1.4,0,46)

func place_drop(i):
	var drop = drops[i]
	# Each half of the lap gets a random spot away from ramps and nitro.
	for attempt in 64:
		var s = (i+drop_rng.randf_range(0.12,0.88))*road.length/2.0
		var lane=drop_rng.randf_range(-31.0,31.0)
		var p=road.pos(s,lane)
		var clear = not road.at_crossing(p,92)
		for car in cars:
			if car.p.distance_to(p)<115 or player.p.distance_to(p)<155:clear=false
		for can in cans:
			if can.pos.distance_to(p)<78:clear=false
		for other in drops:
			if other.life>0 and other.pos.distance_to(p)<145:clear=false
		for jump in road.spec.jumps:
			if absf(road.loop_delta(s,jump*road.length))<105:clear=false
		if clear:
			drop.pos=p
			drop.s=s
			drop.lane=lane
			drop.life=drop_rng.randf_range(8.0,14.0)
			drop.wait=0.0
			return
	drop.wait=0.6

func in_range(c,source=null):
	if source==null:source=player
	return c.id!=source.id and not protected_from_hit(c) and source.p.distance_squared_to(c.p)<=BLAST_RADIUS*BLAST_RADIUS

func target_count(source=null):
	var targets=0
	for c in cars:
		if in_range(c,source):targets+=1
	return targets

func collect_drop(drop):
	# Only one driver gets the pickup. A full rack, a high jump or a
	# finished car can't snatch it away from the next bumper.
	var best=30.0*30.0
	var taker=null
	for c in cars:
		if c.finish>=0 or c.z>=14 or c.stun>0:continue
		if (bombs>=BOMB_LIMIT if c.id==PLAYER else c.payload>0):continue
		var d=c.p.distance_squared_to(drop.pos)
		if d<best:
			best=d
			taker=c
	if taker==null:return
	if taker.id==PLAYER:bombs+=1
	else:taker.payload=1
	drop.life=0
	events.append(["bomb",drop.pos,taker.id==PLAYER,taker.id])

# Compare total distance, not screen position or distance modulo one lap.
# A lock follows the car leading when the button was tapped, even in a pass.
func leader_id():
	if solo or complete or not finished.is_empty():return -1
	var leader=player
	for c in cars:
		if c.s>leader.s:leader=c
	return leader.id if leader.id!=PLAYER else -1

func protected_from_hit(c):
	return c.safe>0 or c.stun>0 or c.grace>0 or c.finish>=0

func launch_block():
	if solo or complete or player.finish>=0:return "RACE OVER"
	if lock_id>=0:return "TRACKING"
	if struck:return "ONE PER HEAT"
	if missiles<=0:return "RESTOCK IN GARAGE"
	if player.stun>0:return "STALLED"
	var id=leader_id()
	if id<0:return "YOU LEAD" if finished.is_empty() else "LEADER FINISHED"
	if protected_from_hit(cars[id]):return "LEADER RECOVERING"
	return ""

func tick_missile(launch):
	if lock_id<0:
		if not launch:return
		var why=launch_block()
		if why!="":
			events.append(["miss",player.p,true,why])
			return
		lock_id=leader_id()
		missiles-=1
		flight=FLIGHT_TICKS
		events.append(["launch",cars[lock_id].p,true,lock_id])
		return
	var target=cars[lock_id]
	flight-=1
	if protected_from_hit(target):
		# A rival bomb or a finish beat us to it. No stacking stuns or lost ammo.
		cancel_lock()
	elif flight<=0:
		stall(target)
		struck=true
		events.append(["strike",target.p-Vector2(0,target.z),true,lock_id])
		lock_id=-1

func cancel_lock():
	if lock_id<0:return
	missiles+=1
	lock_id=-1
	flight=0
	events.append(["miss",player.p,true,"LOCK LOST   /   REFUNDED"])

# Both weapons interrupt fuses and use exactly the same steel and recovery rules.
func stall(c):
	var saved=Armor.block(c.plate)
	c.stun=STUN_TIME*(1.0-saved)*c.recover
	c.grace=c.stun+1.65
	c.blasted+=1
	c.blocked+=saved
	c.dents+=ceili(3.0*(1.0-saved))
	c.nitro=0.0
	c.turn=0.0
	c.stuck=0.0
	c.fuse=0.0
	c.v*=lerpf(0.32,1.0,saved)
	if saved>0:
		Armor.hit(c.plate,c.wear)
		steel_dirty=true

func blast(source):
	var count=0
	var hit_player=false
	for c in cars:
		if not in_range(c,source):continue
		stall(c)
		if c.id==PLAYER:hit_player=true
		count+=1
	if count==0:return
	blast_center=source.p
	if source.id==PLAYER:
		bombs-=1
		blast_wait=BLAST_DELAY
		blast_count+=count
	else:
		source.payload-=1
		source.reload=BLAST_DELAY
		rival_blasts+=1
	events.append(["blast",blast_center,source.id==PLAYER,count,source.id,hit_player])

func tick_bombs(detonate):
	blast_wait=maxf(0.0,blast_wait-TIMESTEP)
	for c in cars:
		c.grace=maxf(0.0,c.grace-TIMESTEP)
		c.reload=maxf(0.0,c.reload-TIMESTEP)
	for i in drops.size():
		var d=drops[i]
		if d.life<=0:
			d.wait-=TIMESTEP
			if d.wait<=0:place_drop(i)
			continue
		d.life-=TIMESTEP
		collect_drop(d)
		if d.life<=0:d.wait=drop_rng.randf_range(6.5,10.0)
	if detonate and blast_wait<=0 and player.finish<0 and player.stun<=0:
		if bombs<=0 or target_count()==0:
			events.append(["miss",player.p,true,"NO BOMBS" if bombs<=0 else "NO RIVALS IN RANGE"])
		else:blast(player)
	# Wind-up gives the player time to outrun the ring or interrupt with a blast.
	# An AI can only spend a pickup, and any other racer is a valid target.
	for c in cars:
		if c.id==PLAYER or c.finish>=0 or c.payload==0 or c.stun>0 or c.reload>0 or time<2.0:continue
		if c.fuse>0:
			c.fuse=maxf(0.0,c.fuse-TIMESTEP)
			if c.fuse<=0:
				if target_count(c)>0:blast(c)
				else:c.reload=0.7
		elif target_count(c)>0:
			c.fuse=[1.2,0.88,0.65][difficulty]
			events.append(["fuse",c.p,in_range(player,c),c.id])

func reward(c,amount):
	c.boost = minf(c.boost+amount,3.0)

func ai(c):
	# Pick a line at human intervals. Use the same acceleration, collisions,
	# boost inventory and steering limits as the player.
	c.think-=TIMESTEP
	c.attack-=TIMESTEP
	var curve=road.tangent(c.s).angle_to(road.tangent(c.s+86.0))
	if c.think<=0:
		c.think=rng.randf_range(0.34,0.76)*[1.65,1.0,0.72][difficulty]
		var wander=[24.0,13.0,8.0][difficulty]
		c.choice=rng.randf_range(-wander,wander)
		var nearest=96.0
		for rival in cars:
			if rival.id==c.id or rival.finish>=0:continue
			var gap=road.loop_delta(c.s,rival.s)
			if gap<=0 or gap>=nearest:continue
			nearest=gap
			if c.mass>rival.mass*1.15 and c.nitro<=0 and absf(rival.lane)<26:
				c.choice=rival.lane
			else:
				c.choice=-26.0 if rival.lane>0 else 26.0
	var lane=clampf(c.choice+curve*[18,25,31][difficulty],-31,31)
	if c.id!=PLAYER and difficulty>0 and absf(curve)<0.67:
		# A bomb has priority when it's available. With a full rack chase
		# lightning instead. Ignore pickups behind us at the crossover.
		var reach=190.0
		if not c.payload:
			for d in drops:
				if d.life<=0:continue
				var gap=road.loop_delta(c.s,d.s)
				if gap>0 and gap<reach:
					lane=d.lane
					reach=gap
		if reach==190.0 and c.boost<1.6 and (not local_grid or c.id==1):
			for can in cans:
				if can.respawn>0:continue
				var gap=road.loop_delta(c.s,can.s)
				if gap>0 and gap<reach:
					lane=can.lane
					reach=gap
	var speed=c.v.length()
	var target=road.pos(c.s+47+speed*0.096,lane)
	var diff=wrapf((target-c.p).angle()-c.rot,-PI,PI)
	var steer=clampf(diff*2.0,-1,1)
	var pace=[0.82,1.043,1.101][difficulty]*c.pace
	if local_grid:pace=c.pace*(0.976 if c.id==1 else 0.918)
	if c.model.get("home","")==road.spec.id:pace*=1.015
	# No braking for the player. A small catch-up allowance ends before the stripe.
	if player.s-c.s>95 and c.s<road.length*laps-300:
		pace*=1.0+minf((player.s-c.s-95)*0.00018,0.05)
	var speed_factor=pace*clampf(1.055-absf(curve)*[0.24,0.176,0.14][difficulty],0.64,1.0)
	var launch=difficulty>0 and ticks==1 and (difficulty==2 or c.id%2==1)
	if local_grid:launch=c.id==1 and ticks==1
	var sprint=road.length*laps-c.s<260 and difficulty>0
	var straight=absf(curve)<[0.35,0.50,0.56][difficulty] and absf(diff)<0.47
	var fire=c.boost>=1 and c.nitro<=0 and (launch or (speed>132 and straight and (c.attack<=0 or sprint)))
	if fire:
		var delay=[1.8,0.49,0.32][difficulty]
		if local_grid:delay=0.65 if c.id==1 else 0.87
		c.attack=rng.randf_range(3.4,5.2)*delay
	return [steer,false,fire,speed_factor]

func recover(c):
	c.p = road.pos(c.max_s,0)
	c.s = c.max_s
	c.lane = 0
	c.v = road.tangent(c.s)*85
	c.rot = c.v.angle()
	c.turn = 0.0
	c.stuck = 0
	c.wrong = 0
	c.safe = 1.0
	c.nitro = 0
	if c.id==PLAYER: events.append(["rescue",c.p])

func drive(c, control:Array):
	var dt = TIMESTEP
	var human = c.id==PLAYER
	var steer = control[0]
	var brake = control[1]
	var old_s = c.s
	c.hit = maxf(0,c.hit-dt)
	c.cool = maxf(0,c.cool-dt)
	c.safe = maxf(0,c.safe-dt)
	c.nitro = maxf(0,c.nitro-dt)
	if control[2] and c.boost>=0.999 and c.nitro<=0:
		c.boost = maxf(0,c.boost-1.0)
		c.shots += 1
		c.nitro = c.burst
		events.append(["boost",c.p,human])
	var velocity = c.v.length()
	var now = road.tangent(c.s)
	var dirt = maxf(0,absf(c.lane)-road.width*0.42)
	c.mud = false
	if c.air<=0:
		for spot in road.spec.mud:
			var along = road.loop_delta(c.s,spot[0]*road.length)
			if pow(along/48.0,2)+pow((c.lane-spot[1])/22.0,2)<1:
				c.mud = true
	var slip = brake or c.mud
	var wheel = 3.3+c.grip*0.135
	if brake: wheel *= 1.26
	var want = steer*wheel
	if human and assist:
		# Neutral assist follows the bend at reduced pace. Thumb input
		# gives control of the line, and carrying the turn earns full pace.
		var bend = now.angle_to(road.tangent(c.s+49))
		var angle = now.angle()+bend*0.47-clampf(c.lane*0.008,-0.65,0.65)
		var correction = wrapf(angle-c.rot,-PI,PI)
		want = clampf(correction*6.3+bend*velocity/57.0,-wheel,wheel)
		want += steer*wheel*(0.92 if brake else 0.69)
		want = clampf(want,-wheel*1.2,wheel*1.2)
	c.turn = lerpf(c.turn,want,dt*(11 if brake else 14))
	c.rot = wrapf(c.rot + c.turn*dt*(0.54 if c.air>0 else 1.0),-PI,PI)
	var f = Vector2.from_angle(c.rot)
	var side = f.rotated(PI/2)
	var forward = c.v.dot(f)
	var lateral = c.v.dot(side)
	var top = c.speed*control[3]
	if human and assist and absf(steer)<0.15:
		top *= 0.84
	if c.nitro>0: top *= 1.52
	if brake: top *= 0.49
	elif c.mud: top *= lerpf(0.63 if c.nitro<=0 else 0.86,1.0,c.wade)
	if dirt>0: top *= clampf(1.0-dirt*0.026,0.46,1)
	if c.air>0:
		c.air = maxf(0,c.air-dt)
		c.z = 24.0*sin(PI*c.air/c.hang)
		if c.air<=0:
			c.z = 0
			c.landings += 1
			events.append(["land",c.p,human])
			reward(c,c.land)
	else:
		var force = (223+14*c.grip)/c.mass*c.launch
		if c.nitro>0: force = 700
		if forward>top: force = 395 if brake or dirt>0 or c.mud else 135
		forward = move_toward(forward,top,force*dt)
		var bite = (6.8+c.grip*0.75)*(0.35 if brake else lerpf(0.35,1.0,c.wade) if slip else 1.0)
		lateral *= exp(-bite*dt)
		c.v = f*forward+side*lateral
	c.skid = absf(lateral)
	if c.skid>42 and velocity>123 and c.air<=0 and brake:
		c.slide += dt
		reward(c,dt*0.47*c.slip)
	c.p += c.v*dt
	c.s = road.project(c.p,old_s)
	c.lane = road.offset(c.p,c.s)
	var wall = road.width*0.5 + 6.0
	if absf(c.lane)>wall:
		var normal = road.tangent(c.s).rotated(PI/2)*signf(c.lane)
		c.p -= normal*(absf(c.lane)-wall)
		var vn = c.v.dot(normal)
		c.lane = clampf(c.lane,-wall,wall)
		if vn>0: c.v -= normal*vn*1.36
		c.rot = lerp_angle(c.rot, road.tangent(c.s).angle(), 0.22)
		if vn>80 and c.cool<=0:
			c.cool = 0.35
			events.append(["wall",c.p,human])
	if c.s>c.max_s+0.3:
		c.max_s = c.s
		c.stuck = 0
	else:
		c.stuck += dt
	if f.dot(now)<-0.35: c.wrong += dt
	else: c.wrong = 0
	if c.stuck>1.65 or c.wrong>1.05: recover(c)
	if c.air<=0 and velocity>90 and absf(c.lane)<road.width*0.37:
		for j in road.spec.jumps:
			var d = road.loop_delta(old_s,j*road.length)
			if d>0 and d<=c.s-old_s:
				c.hang = clampf(velocity*0.00155,0.26,0.47)
				c.air = c.hang
				c.jumps += 1
				events.append(["jump",c.p,human])
				break
	for can in cans:
		if can.respawn<=0 and c.z<14 and can.pos.distance_squared_to(c.p)<820 and c.boost<2.99:
			can.respawn = 5.5
			reward(c,1)
			c.bottles += 1
			events.append(["can",c.p,human])

func contact(a,b):
	if a.safe>0 or b.safe>0 or absf(a.z-b.z)>10 or a.p.distance_squared_to(b.p)>2900: return
	# Two discs per chassis give side-swipes and bumper hits different leverage.
	var f1 = Vector2.from_angle(a.rot)*10.5
	var f2 = Vector2.from_angle(b.rot)*10.5
	var sep = b.p-a.p
	var best_d = 24.5*24.5
	var best_n = Vector2.ZERO
	for dv in [sep+f2-f1,sep+f2+f1,sep-f2+f1,sep-f2-f1]:
		if dv.length_squared()<best_d:
			best_d = dv.length_squared()
			best_n = dv
	if best_d>=24.5*24.5: return
	var n = best_n.normalized() if best_d>0.01 else Vector2.RIGHT
	var overlap = 24.5-sqrt(best_d)
	var wa = (1.0/a.mass)/(1.0/a.mass+1.0/b.mass)
	a.p -= n*overlap*wa
	b.p += n*overlap*(1-wa)
	var close = (a.v-b.v).dot(n)
	if close<0: return
	var hard = close>27 and a.hit<=0 and b.hit<=0
	var impulse = minf(345,1.46*close+(39 if hard else 0))
	a.v -= n*impulse*wa
	b.v += n*impulse*(1.0-wa)
	if hard:
		a.hit = 0.34
		b.hit = 0.34
		a.rot -= f1.normalized().cross(n)*0.18*wa
		b.rot += f2.normalized().cross(n)*0.18*(1-wa)
		for c in [a,b]:
			c.dents += 1
			if road.at_crossing(c.p,88):c.cross_hits+=1
			c.hits += 1
			reward(c,(0.67 if close>87 else 0.43)*c.contact)
		events.append(["slam",(a.p+b.p)*0.5,a.id==0 or b.id==0,close,b.id])

func tick(control:Array,detonate:=false,launch:=false):
	events.clear()
	steel_dirty=false
	if complete: return
	ticks += 1
	time = ticks*TIMESTEP
	for can in cans: can.respawn -= TIMESTEP
	if not solo:
		tick_bombs(detonate)
		tick_missile(launch)
	for c in cars:
		if c.finish>=0: continue
		if c.stun>0:
			# Cut throttle and steering. Gravity, contact and the track still apply.
			c.stun=maxf(0.0,c.stun-TIMESTEP)
			c.stuck=0.0
			c.wrong=0.0
			drive(c,[0.0,false,false,0.0])
		else:
			drive(c,control if c.id==0 else ai(c))
	for i in range(cars.size()):
		if cars[i].finish>=0: continue
		for j in range(i+1,cars.size()):
			if cars[j].finish<0: contact(cars[i],cars[j])
	if solo and ticks%3==1:
		recording.append(Vector3(player.p.x,player.p.y,player.rot))
	var crossing = []
	var before = rank
	rank = 1
	for c in cars:
		if c.id!=0 and c.s>player.s: rank += 1
		if c.finish>=0: continue
		if c.s>=(c.lap+1)*road.length:
			c.lap += 1
			if c.id==0:
				var split = time-lap_start
				best = minf(best,split)
				lap_start = time
				events.append(["lap",c.p,split])
			if c.lap>=laps: crossing.append(c)
	crossing.sort_custom(func(a,b):return a.s>b.s)
	for c in crossing:
		c.finish = time
		finished.append(c)
	if lock_id>=0 and (player.finish>=0 or cars[lock_id].finish>=0):cancel_lock()
	if rank<before and time>1.0: overtakes += before-rank
	if player.finish>=0:
		complete = true
		results = finished.duplicate()
		var rest = cars.filter(func(c):return c.finish<0)
		rest.sort_custom(func(a,b):return a.s>b.s)
		results.append_array(rest)
		rank = results.find(player)+1
		# Keep the incentive to race, even after an expensive spin. Stunts
		# supplement a finish but cannot turn a farmed fifth into a win.
		race_purse=0 if solo else ([42,12][rank-1] if cars.size()==2 else PURSES[rank-1])
		stunt_pay=0 if solo else mini(16,mini(5,player.hits)*2+mini(6,player.landings))
		coins=roundi((race_purse+stunt_pay)*[0.72,1.0,1.25][difficulty])
