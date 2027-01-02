extends "res://game/canvas.gd"
var heat
var trails = []
var sparks = []
var ghost = []
var clock := 0.0
var g
var rng = RandomNumberGenerator.new()
var tint
var halo = 0.0
var vapor=PackedVector2Array()
var uplink=Vector2.ZERO
var impact=0.0
var impact_at=Vector2.ZERO

func setup(game):
	g = game
	heat = game.heat
	ghost = g.ghost
	tint = Color(heat.road.spec.dust)
	trails.clear()
	vapor.clear()
	impact=0.0
	sparks.clear()
	clock = 0
	halo = 0.0

func emit(p,v,color,size,life,kind):
	if sparks.size()<185: sparks.append([p,v,color,size,life,life,kind])

func burst(p,kind):
	if kind=="strike":
		impact=0.55
		impact_at=p
		for j in 36:
			var v=Vector2.from_angle(j*TAU/36)*rng.randf_range(210,520)
			emit(p,v,[RED,GOLD,PAPER][j%3],3.5,0.45,1)
		return
	if kind=="blast":
		halo=0.46
		for j in 26:
			var speed = rng.randf_range(255,710)
			emit(p,Vector2.from_angle(j*TAU/26)*speed,[LILAC,WHITE,GOLD][j%3],4.0,0.36,1)
		for c in heat.cars:
			if c.stun>0:burst(c.p,"slam")
		return
	for i in range(14 if kind=="slam" else 8):
		var speed = rng.randf_range(50,255)
		var v = Vector2.from_angle(rng.randf()*TAU)*speed
		if kind=="slam" or kind=="wall":
			emit(p,v,[GOLD,WHITE,RED][i%3],rng.randf_range(1.8,3.3),rng.randf_range(0.13,0.39),1)
		elif kind in ["can","bomb"]:
			emit(p,v*0.57,TEAL if kind=="can" else LILAC,3.5,0.3,1)
		else:
			emit(p,v*0.55,tint,7.0,0.4,0)

func step(dt):
	clock += dt
	impact=maxf(0,impact-dt)
	update_flight()
	halo = maxf(0,halo-dt)
	for s in sparks:
		s[0] += s[1]*dt
		s[1] *= 0.96
		s[4] -= dt
	for i in range(sparks.size()-1,-1,-1):
		if sparks[i][4]<=0: sparks.remove_at(i)
	while not trails.is_empty() and trails[0][2]+3.1<clock:
		trails.pop_front()
	for c in heat.cars:
		if c.finish>=0 or c.air>0 or c.v.length()<60: continue
		var f = Vector2.from_angle(c.rot)
		var side = f.rotated(PI/2)
		var start = c.p-f*c.model.race_size.y*0.32
		var slip = c.skid>42 or c.mud or c.nitro>0
		if slip or heat.ticks%3==c.id%3:
			var v = -c.v*0.2+side*rng.randf_range(-52,52)
			var d = Color("713520") if c.mud else tint
			emit(start+side*rng.randf_range(-12,12),v,d,rng.randf_range(2,6),0.3 if slip else 0.22,0)
		if slip:
			for i in [-1,1]:
				var pt = start+side*c.model.race_size.x*0.33*i
				trails.append([pt,pt-c.v*dt*1.4,clock])
	queue_redraw()

func vehicle(c):
	var p = c.p
	if c.safe>0 and fmod(c.safe,0.16)<0.07: return
	var own = c.id==0
	var size = 1.0+c.z*0.01
	var body: Vector2 = c.model.race_size
	var car_y = Vector2(0,c.z)
	if own:
		var radius = maxf(30.0,body.y*0.5+3.5)+1.5*sin(clock*8)
		draw_arc(p,radius,0,TAU,36,Color("141314c7"),5,true)
		draw_arc(p,radius,0,TAU,36,GOLD,2.6,true)
		if g.chain>=3 and g.heat.time<g.chain_until:
			draw_arc(p,radius+8.0,-g.clock*4.0,TAU*0.72-g.clock*4.0,24,RED,3.2,true)
	if c.nitro>0:
		var tail = p-Vector2.from_angle(c.rot)*(body.y*0.5-11)-car_y
		for a in [-1,1]:
			var at = tail+Vector2.from_angle(c.rot+PI/2)*a*body.x*0.25
			var end = at-Vector2.from_angle(c.rot)*(25+10*sin(clock*65))
			draw_line(at,end,RED,8,true)
			draw_line(at,end.lerp(at,0.26),GOLD,5,true)
	draw_set_transform(p+Vector2(3,5),c.rot+PI/2)
	draw_body(c.model,Vector2.ZERO,1.045,Color("190f16b7"))
	draw_set_transform(p-car_y,c.rot+PI/2,Vector2.ONE*size)
	draw_body(c.model,Vector2.ZERO)
	draw_plates(c.model,Vector2.ZERO,1.0,c.plate)
	# Keep the bright edge readable even when a mip level averages it into the paint.
	if c.model.trim.size()>=2:
		draw_polyline(c.model.trim,Color("041419c0"),2.05,true)
		draw_polyline(c.model.trim,Color("fff6dbed"),1.08,true)
	var lift = 0.0
	if heat.road.spec.get("night",false):
		lift = smoothstep(0.25,0.66,3.0-g.countdown)
		headlights(c.model,Vector2.ZERO,1.0,lift,58.0)
	if lift==0.0 and c.model.get("lamps",{}).get("type","")=="popup":
		var y = (c.model.lamps.y-0.5)*body.y
		for side in [-1,1]:
			var x = side*c.model.lamps.x*body.x
			draw_rect(Rect2(x-1.8,y-1.25,3.6,2.55),Color("210f17bb"),false,0.77,true)
	if c.hit>0.24: draw_body(c.model,Vector2.ZERO,1.0,Color("ffdb7a89"))
	for i in mini(6,c.dents):
		var p0 = Vector2([10,-10,9,-10,8,-7][i],[-17,15,7,-6,18,-19][i])*body/Vector2(28,50)
		draw_circle(p0,2.4,Color("4a180cc4"))
		draw_line(p0,p0+Vector2(-2,4),Color("ffdf9a"),1,true)
	draw_set_transform(Vector2.ZERO)
	if c.stun>0.0:
		var origin=p-car_y-Vector2(0,32)
		for i in 3:
			var a=clock*8.0+i*TAU/3.0
			var star=origin+Vector2((i-1)*14,sin(a)*4)
			draw_circle(star,7.1,INK)
			lightning(star,0.49,GOLD if i==0 else LILAC)
		draw_arc(p-car_y,28.0,-PI/2,-PI/2+TAU*c.stun/heat.STUN_TIME,36,Color("c689ff"),3.2,true)
	if c.payload>0:
		var spot=p-car_y-Vector2(0,body.y*0.5+13)
		draw_circle(spot,12.5,RED if c.fuse>0 else VIOLET)
		image_rect(Bomb,spot.x-11,spot.y-12,23,23)
	if not own and g.mode==g.Duel and g.duel.get("pack",false) and c.model.racer==g.duel.who and g.countdown<=0:
		var rival=p-car_y+Vector2(0,body.y/2+14)
		slab(rival.x-31,rival.y-10,62,20,INK,3)
		label(c.model.driver,rival.x,rival.y,16,LILAC,Head,1,57)
	if own:
		var tag = p-car_y-Vector2(0,maxf(44.0,body.y*size*0.5+18))
		slab(tag.x-21,tag.y-11,42,20,INK,3)
		label("YOU",tag.x,tag.y-2,17,GOLD,Head,1)
		draw_colored_polygon(PackedVector2Array([tag+Vector2(-6,8),tag+Vector2(6,8),tag+Vector2(0,15)]),GOLD)

func names():
	# Introduce the grid while the lights count down.
	for c in heat.cars:
		if c.id==0 or not c.model.has("driver"):continue
		var at = c.p+Vector2(0,c.model.race_size.y*0.5+15)
		var sx = Head.get_string_size(c.model.driver,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+12
		slab(at.x-sx/2,at.y-9,sx,18,INK,2)
		label(c.model.driver,at.x,at.y-1,16,PAPER,Head,1)

func _draw():
	if not heat:return
	for t in trails:
		draw_line(t[0],t[1],Color(0.16,0.08,0.04,0.46*(1-(clock-t[2])/3.11)),2.3,true)
	for can in heat.cans:
		if can.respawn>0: continue
		var p = can.pos+Vector2(0,2*sin(7*clock+can.pos.x))
		draw_circle(p,18+sin(clock*7)*2,Color("89fff830"))
		draw_circle(p,14.5,INK)
		draw_arc(p,13,0,TAU,24,TEAL,2.8,true)
		lightning(p,0.75,TEAL)
	for d in heat.drops:
		if d.life<=0:continue
		var p=d.pos+Vector2(0,2.5*sin(clock*6.5+d.pos.x))
		var pulse=sin(clock*(7 if d.life>1.5 else 18))
		draw_circle(p,22+2*pulse,Color("ac58ff68"))
		draw_circle(p,17,VIOLET)
		draw_arc(p,17,0,TAU,28,LILAC,2,true)
		image_rect(Bomb,p.x-16,p.y-18,34,34)
	for c in heat.cars:
		if c.fuse>0 and c.finish<0:
			var radius=heat.BLAST_RADIUS
			draw_circle(c.p,radius,Color(RED,0.07+0.045*sin(clock*24)))
			draw_arc(c.p,radius,0,TAU,56,Color(RED,0.78),3,true)
			draw_arc(c.p,radius-5,-PI/2,-PI/2+TAU*minf(c.fuse,1.0),56,GOLD,3,true)
	if halo>0:
		var k=halo/0.46
		var center=heat.blast_center
		var radius=heat.BLAST_RADIUS*(1.0-k*k*k)
		draw_circle(center,radius,Color(0.63,0.29,0.96,0.20*k))
		draw_arc(center,radius,0,TAU,64,Color(VIOLET,k),12.0*k,true)
		draw_arc(center,radius,0,TAU,64,Color(WHITE,k),5.0*k,true)
		draw_arc(center,radius*0.80,0,TAU,64,Color(LILAC,k),5.5*k,true)
	if heat.solo and ghost.size()>1:
		var frame = heat.ticks/3.0
		var i = int(frame)
		if i+1<ghost.size():
			var a=ghost[i]
			var b=ghost[i+1]
			var p=Vector2(a[0],a[1]).lerp(Vector2(b[0],b[1]),frame-i)
			draw_set_transform(p,lerp_angle(a[2],b[2],frame-i)+PI/2)
			draw_body(heat.player.model,Vector2.ZERO,1.0,Color(0.65,1,1,0.54))
			draw_set_transform(Vector2.ZERO)
	for s in sparks:
		var k = s[4]/s[5]
		var col = Color(s[2],minf(1.0,k*1.4))
		if s[6]==1:draw_line(s[0],s[0]-s[1]*0.048,col,s[3],true)
		else:draw_circle(s[0],s[3]*(2.1-k),Color(col,col.a*0.75))
	for i in range(heat.cars.size()-1,-1,-1):
		var c = heat.cars[i]
		if c.finish<0 or c.id==0: vehicle(c)
	draw_flight()
	if g.countdown>0 and not heat.solo:names()

func update_flight():
	if heat.lock_id<0:
		vapor.clear()
		return
	var car=heat.cars[heat.lock_id]
	if heat.flight==heat.FLIGHT_TICKS:
		var x=car.p.x+(-255 if car.p.x>640 else 255)
		uplink=Vector2(x,157)
		vapor.clear()
	var t=1.0-float(heat.flight)/heat.FLIGHT_TICKS
	var target=car.p-Vector2(0,car.z)
	# Every tick the end of the arc is the actual roof, including over a jump.
	var start=uplink+Vector2(22,26)
	var arc=Vector2(0,-74)*sin(t*PI)
	vapor.append(start.lerp(target,t*t)+arc)
	if vapor.size()>15:vapor.remove_at(0)

func draw_flight():
	if heat.lock_id>=0:
		var car=heat.cars[heat.lock_id]
		var target=car.p-Vector2(0,car.z)
		var t=1.0-float(heat.flight)/heat.FLIGHT_TICKS
		crosshair(target,34+(1-t)*21,t*4.6)
		if t<0.74:
			satellite(uplink+Vector2(t*112,-t*54),-0.26+t*0.42,minf(1,4.0*(0.74-t)))
		if vapor.size()>1:
			for i in range(1,vapor.size()):
				var q=float(i)/vapor.size()
				draw_line(vapor[i-1],vapor[i],Color(INK,q*0.7),q*11,true)
				draw_line(vapor[i-1],vapor[i],Color(GOLD.lerp(PAPER,q),q),q*7,true)
			missile_icon(vapor[-1],(vapor[-1]-vapor[-2]).angle(),1.17-0.34*t,0.8+0.2*sin(clock*73))
	if impact<=0:return
	var f=impact/0.55
	var ring=88.0*(1.0-f*f)
	for i in 10:
		var a=TAU*i/10
		var pt=impact_at+Vector2.from_angle(a)*ring*0.64
		draw_circle(pt,(16+i%4*5)*f,Color(INK,f*0.77))
		draw_circle(pt,(12+i%4*5)*f,Color(RED,f))
		draw_circle(pt,(10+i%4*4)*f*f,Color(GOLD,f))
	draw_arc(impact_at,ring,0,TAU,44,Color(GOLD,f),6*f,true)
	draw_circle(impact_at,32*f*f*f,Color(WHITE,f))
