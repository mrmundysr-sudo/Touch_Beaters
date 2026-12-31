extends "res://game/canvas.gd"
# Stable geometry is recorded by the canvas once for the entire heat.
const Sheet = preload("res://art/props/sheet.webp")
const Tour = preload("res://art/props/tour.webp")
var road
var spec
var scene
var rng := RandomNumberGenerator.new()
var grass : Color
var clay : Color
var edge : Color

func setup(r):
	road = r
	spec = r.spec
	grass = Color(spec.ground)
	clay = Color(spec.road)
	edge = Color(spec.edge)
	scene = load("res://art/towns/"+spec.view+".webp")
	rng.seed = spec.id.hash()
	queue_redraw()

func prop(id,x,y,size):
	var i = int(id)%16
	draw_circle(Vector2(x+size*0.1,y+size*0.28),size*0.31,Color("36170c42"))
	draw_texture_rect_region(Tour if id>=16 else Sheet,Rect2(x-size*0.5,y-size*0.5,size,size),Rect2((i%4)*256+1,(i/4)*256+1,254,254))

func pipe(lane,thickness,tint):
	var path = PackedVector2Array()
	for j in road.count+1:
		path.append(road.pos(j*road.step,lane))
	draw_polyline(path,tint,thickness,true)

func patch(center,rx,ry,col):
	var pts = PackedVector2Array()
	for i in 28:
		var v = Vector2.from_angle(i*TAU/28)*rng.randf_range(0.85,1.11)
		pts.append(center+Vector2(v.x*rx,v.y*ry))
	draw_colored_polygon(pts,col)

func _draw():
	if not road: return
	rng.seed = spec.id.hash()
	box(-700,-400,2700,1600,grass)
	for i in 145:
		patch(Vector2(rng.randf_range(-390,1680),rng.randf_range(100,800)),rng.randf_range(18,100),rng.randf_range(14,47),Color("20171221") if i%2==0 else Color("ffe57913"))
	for i in 4:
		var strokes = PackedVector2Array()
		for j in 1300:
			var p = Vector2(rng.randf_range(-320,1600),rng.randf_range(95,800))
			strokes.append(p)
			strokes.append(p+Vector2(rng.randf_range(1,5),rng.randf_range(-4,2)))
		draw_multiline(strokes,[Color("ffe99c34"),Color("140d1555"),Color("18473557"),Color("fbd68123")][i],1.45)
	# The horizon extends past both sides on ultrawide displays.
	image_rect(scene,-244,53,1768,96)
	box(-300,139,1900,12,Color("1315199c"))
	for i in 52:
		var x = i*39-330
		var size = rng.randf_range(25,43)
		prop(spec.grass[rng.randi()%spec.grass.size()],x,140,size)
	for i in 2:
		var x = -325 if i==0 else 1234
		for j in 34:
			var px = x+rng.randf_range(0,374)
			var id=spec.grass[rng.randi()%spec.grass.size()] if j%11 else 8
			prop(id,px,rng.randf_range(176,736),rng.randf_range(44,96))
	for j in 37:
		var x = -324+j*54
		prop(spec.grass[rng.randi()%spec.grass.size()],x,661+rng.randf_range(-20,25),rng.randf_range(52,97))
	var w = road.width
	var outside = w/2.0
	pipe(0,w+34,Color("0c121443"))
	pipe(0,w+25,edge.darkened(0.27))
	pipe(0,w+19,edge)
	pipe(0,w+6,clay.darkened(0.17))
	pipe(0,w-4,clay)
	pipe(0,w*0.65,clay.lightened(0.08))
	pipe(0,w*0.37,clay.lightened(0.115))
	for i in range(38):
		var a = rng.randf_range(-w*0.49,w*0.49)
		var offset = rng.randf_range(0,TAU)
		var path = PackedVector2Array()
		for j in range(road.count+1):
			path.append(road.pos(j*road.step,a+4.0*sin(offset+j*TAU*3.0/road.count)))
		draw_polyline(path,Color("fff3bc0b") if i%3==0 else Color("5020170d"),rng.randf_range(0.8,3.2))
	for i in range(5):
		var strokes = PackedVector2Array()
		for j in 1050:
			var s = rng.randf()*road.length
			var p = road.pos(s,rng.randf_range(-outside,outside))
			strokes.append(p)
			strokes.append(p+road.tangent(s)*rng.randf_range(1.0,7.5))
		draw_multiline(strokes,[Color("461d1922"),Color("46241132"),Color("ffefae35"),Color("ffe5b927"),Color("76342a41")][i],1.4)
	for j in 45:
		var s = rng.randf_range(0,road.length)
		var a = rng.randf_range(-outside*0.61,outside*0.61)
		var d = rng.randf_range(-17,17)
		for side in [-9,9]:
			var skid = PackedVector2Array()
			for k in 11:
				skid.append(road.pos(s+k*9,a+side+sin(k*0.29)*d))
			draw_polyline(skid,Color("31151b21"),2,true)
	# Leave the intersection open on crossing tracks.
	for sign_side in [-1,1]:
		var lane = sign_side*(outside+5)
		var qty = roundi(road.length/24.0)
		var pad = road.length/qty
		for i in qty:
			var s = i*pad
			var p = road.pos(s,lane)
			if road.at_crossing(p,118): continue
			var p2 = road.pos(s+pad*0.97,lane)
			var shade = Color("ff6439") if i%4<2 else Color("ffe7bb")
			draw_line(p+Vector2(0,4),p2+Vector2(0,4),Color("291f26"),8,true)
			draw_line(p,p2,shade,6,true)
			draw_line(p-Vector2(0,2),p2-Vector2(0,2),shade.lightened(0.32),1.6,true)
			if i%3==0:
				var q = road.pos(s,sign_side*(outside+13))
				draw_circle(q+Vector2(1,2),5,INK)
				draw_arc(q,4,0,TAU,12,Color("655253"),2,true)
	for item in spec.props: prop(item[0],item[1],item[2],item[3])
	var b = spec.board
	draw_set_transform(Vector2(b[0],b[1]),-0.045)
	for x in [-52,52]: box(x,1,5,25,INK)
	box(-83,-19,166,39,INK)
	box(-80,-16,160,31,GOLD)
	label(spec.sign,0,-1,24,INK,Big,1,148)
	draw_set_transform(Vector2.ZERO)
	for i in range(1,13):
		var s = i*road.length/13.0
		var p = road.pos(s,-outside*0.66)
		if road.at_crossing(p,120): continue
		point_arrow(p,road.tangent(s).angle(),8,Color("ffebac99"),3)
	for spot in spec.mud:
		var s = spot[0]*road.length
		draw_set_transform(road.pos(s,spot[1]),road.tangent(s).angle())
		patch(Vector2.ZERO,51,23,Color("52262a"))
		patch(Vector2.ZERO,44,17,Color("754131"))
		for i in range(10):
			var p = Vector2(rng.randf_range(-34,24),rng.randf_range(-13,13))
			draw_line(p,p+Vector2(10,0),Color("d58855"),1.5,true)
	for f in spec.jumps:
		var s = f*road.length
		draw_set_transform(road.pos(s),road.tangent(s).angle())
		var h = w*0.37
		box(-19,-h,26,h*2,Color("411a13ad"))
		for i in range(6):
			box(-24+i*4,-h,4,2*h,Color("805037").lightened(i*0.062))
		for side in [-1,1]:
			box(-25,side*h-3,27,6,INK)
			for j in 3: box(-25+j*9,side*h-3,5,6,GOLD)
		for i in [-1,0,1]:
			point_arrow(Vector2(-12,h*0.58*i),0.0,9.0,INK,9)
			point_arrow(Vector2(-12,h*0.58*i),0.0,9.0,GOLD,5)
	draw_set_transform(road.pos(0),road.tangent(0).angle())
	box(-12,-outside,24,w,PAPER)
	flag(-10,-outside,20,w,10)
	for side in [-1,1]:
		box(-5,side*outside-6,10,12,INK)
		box(-4,side*outside-6,8,6,GOLD)
	draw_set_transform(Vector2.ZERO)
