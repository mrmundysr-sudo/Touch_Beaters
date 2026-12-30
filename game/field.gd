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

func setup(game):
	g = game
	heat = game.heat
	ghost = g.ghost
	tint = Color(heat.road.spec.dust)
	trails.clear()
	sparks.clear()
	clock = 0
	halo = 0.0

func emit(p,v,color,size,life,kind):
	if sparks.size()<185: sparks.append([p,v,color,size,life,life,kind])

func burst(p,kind):
	for i in range(14 if kind=="slam" else 8):
		var speed = rng.randf_range(50,255)
		var v = Vector2.from_angle(rng.randf()*TAU)*speed
		if kind=="slam" or kind=="wall":
			emit(p,v,[GOLD,WHITE,RED][i%3],rng.randf_range(1.8,3.3),rng.randf_range(0.13,0.39),1)
		elif kind=="can":
			emit(p,v*0.57,TEAL,3.5,0.3,1)
		else:
			emit(p,v*0.55,tint,7.0,0.4,0)

func step(dt):
	clock += dt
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
		var start = c.p-f*16
		var slip = c.skid>42 or c.mud or c.nitro>0
		if slip or heat.ticks%3==c.id%3:
			var v = -c.v*0.2+side*rng.randf_range(-52,52)
			var d = Color("713520") if c.mud else tint
			emit(start+side*rng.randf_range(-12,12),v,d,rng.randf_range(2,6),0.3 if slip else 0.22,0)
		if slip:
			for i in [-1,1]:
				var pt = start+side*9*i
				trails.append([pt,pt-c.v*dt*1.4,clock])
	queue_redraw()

func vehicle(c):
	var p = c.p
	if c.safe>0 and fmod(c.safe,0.16)<0.07: return
	var own = c.id==0
	var size = 1.0+c.z*0.01
	var car_y = Vector2(0,c.z)
	if own:
		draw_arc(p,30.0+2.0*sin(clock*8),0,TAU,36,Color("141314c7"),5,true)
		draw_arc(p,30.0+2.0*sin(clock*8),0,TAU,36,GOLD,2.6,true)
	if c.nitro>0:
		var tail = p-Vector2.from_angle(c.rot)*14-car_y
		for a in [-1,1]:
			var at = tail+Vector2.from_angle(c.rot+PI/2)*a*7
			var end = at-Vector2.from_angle(c.rot)*(25+10*sin(clock*65))
			draw_line(at,end,RED,8,true)
			draw_line(at,end.lerp(at,0.26),GOLD,5,true)
	draw_set_transform(p+Vector2(3,5),c.rot+PI/2)
	image_rect(c.model.sprite,-15,-25,30,53,Color("190f16b7"))
	draw_set_transform(p-car_y,c.rot+PI/2,Vector2.ONE*size)
	if heat.road.spec.id=="copper":
		for x in [-8,8]:
			draw_colored_polygon(PackedVector2Array([Vector2(x,-20),Vector2(x-18,-76),Vector2(x+18,-76)]),Color("fff2a64d"))
	image_rect(c.model.sprite,-14,-25,28,50)
	if c.hit>0.24: image_rect(c.model.sprite,-14,-25,28,50,Color("ffdb7a89"))
	for i in mini(6,c.dents):
		var p0 = Vector2([10,-10,9,-11,8,-7][i],[-17,15,7,-6,18,-19][i])
		draw_circle(p0,2.4,Color("4a180cc4"))
		draw_line(p0,p0+Vector2(-2,4),Color("ffdf9a"),1,true)
	draw_set_transform(Vector2.ZERO)
	if own:
		var tag = p-car_y-Vector2(0,44)
		slab(tag.x-21,tag.y-11,42,20,INK,3)
		label("YOU",tag.x,tag.y-2,17,GOLD,Head,1)
		draw_colored_polygon(PackedVector2Array([tag+Vector2(-6,8),tag+Vector2(6,8),tag+Vector2(0,15)]),GOLD)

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
	if heat.solo and ghost.size()>1:
		var frame = heat.ticks/3.0
		var i = int(frame)
		if i+1<ghost.size():
			var a=ghost[i]
			var b=ghost[i+1]
			var p=Vector2(a[0],a[1]).lerp(Vector2(b[0],b[1]),frame-i)
			draw_set_transform(p,lerp_angle(a[2],b[2],frame-i)+PI/2)
			image_rect(heat.player.model.sprite,-14,-25,28,50,Color(0.65,1,1,0.54))
			draw_set_transform(Vector2.ZERO)
	for s in sparks:
		var k = s[4]/s[5]
		var col = Color(s[2],minf(1.0,k*1.4))
		if s[6]==1:draw_line(s[0],s[0]-s[1]*0.048,col,s[3],true)
		else:draw_circle(s[0],s[3]*(2.1-k),Color(col,col.a*0.75))
	for i in range(heat.cars.size()-1,-1,-1):
		var c = heat.cars[i]
		if c.finish<0 or c.id==0: vehicle(c)
