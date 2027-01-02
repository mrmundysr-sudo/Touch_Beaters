extends Node2D

const Head = preload("res://fonts/barlow-condensed/head.ttf")
const Big = preload("res://fonts/bebas-neue/display.ttf")
const Pen = preload("res://fonts/caveat/ink.ttf")
const Bomb = preload("res://art/bomb.webp")
const VIOLET = Color("7535bd")
const LILAC = Color("e7acff")
const INK = Color("091821")
const DARK = Color("102631")
const PAPER = Color("fff0d2")
const FADE = Color("adc3c2")
const TEAL = Color("4de2d1")
const GOLD = Color("ffca34")
const RED = Color("ff562b")
const SLATE = Color("21404c")
const WHITE = Color("fffbee")

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func line(x,y,u,v,c,w=2):
	draw_line(Vector2(x,y),Vector2(u,v),c,w,true)

func label(s,x,y,sz=24,c=PAPER,font=Head,align=0,limit=0,outline=0):
	var txt = str(s)
	var width = font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if limit>0 and width>limit:
		sz = maxi(10,floori(sz*limit/width))
		width = font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var p = Vector2(roundf(x-align*width*0.5),roundf(y+(font.get_ascent(sz)-font.get_descent(sz))*0.5))
	if outline>0:
		draw_string_outline(font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,outline,INK)
	draw_string(font,p,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func slab(x,y,w,h,c,k=9):
	draw_colored_polygon(PackedVector2Array([Vector2(x+k,y),Vector2(x+w+k,y),Vector2(x+w-k,y+h),Vector2(x-k,y+h)]),c)

func flag(x,y,w,h,n=10,c=PAPER):
	box(x,y,w,h,INK)
	for j in range(ceili(h/float(n))):
		for i in range(j%2,ceili(w/float(n)),2):
			box(x+i*n,y+j*n,min(w-i*n,n),min(h-j*n,n),c)

func image_rect(tex,x,y,w,h,col=Color.WHITE):
	draw_texture_rect(tex,Rect2(x,y,w,h),false,col)

func draw_body(car, at: Vector2, magnification := 1.0, tint := Color.WHITE):
	var size: Vector2 = car.race_size * magnification
	draw_texture_rect(car.sprite,Rect2(at-size*0.5,size),false,tint)

func headlights(car, at: Vector2, magnification: float, lift: float, reach: float):
	if lift<=0.0:return
	var lamps = car.get("lamps",{"type":"round","x":0.3,"y":0.05})
	var size: Vector2 = car.race_size * magnification
	var popup = lamps.type=="popup"
	var fade = Color(1,0.9,0.51,0)
	var radius = size.x * (0.046 if lamps.type=="twins" else 0.063)
	for side in [-1,1]:
		var lamp = at+size*Vector2(lamps.x*side,lamps.y-0.5)
		# Let the old pop-ups open a fraction out of sync, like the ad promises.
		var raised = lift
		if popup:
			raised = smoothstep(0.0,0.73,lift) if side<0 else smoothstep(0.35,1.0,lift)
			var h = radius * raised
			lamp.y -= h*0.62
			if h>0.0:
				var l = lamp.x-radius*1.12
				var paint = Color(car.paint)
				box(l-0.13*radius,lamp.y-0.77*h,radius*2.5,3.08*h,INK)
				box(l,lamp.y+0.9*h,radius*2.23,h*1.18,paint.darkened(0.43))
				box(l,lamp.y+0.9*h,radius*2.23,h*0.18,paint.lightened(0.51))
				box(l,lamp.y-0.73*h,radius*2.23,h*0.15,paint.lightened(0.14))
		var power = smoothstep(0.45 if popup else 0.0,1.0,raised)
		var core = Color(1,0.88,0.48,0.58*power)
		if power<=0.0:continue
		var d = Vector2(radius,0)
		var far = lamp-Vector2(0,reach)
		var width = Vector2(reach*0.32,0)
		draw_polygon(PackedVector2Array([lamp-d,lamp+d,far+width,far-width]),PackedColorArray([core,core,fade,fade]))
		if lamps.type=="beam":continue
		for j in 4:
			draw_circle(lamp,radius*(1.22+0.62*j),Color(1,0.76,0.18,0.079*power))
		var glass = Color(1,0.99,0.8,power)
		if popup:
			draw_circle(lamp,radius*0.84,core)
			draw_circle(lamp,radius*0.64,glass)
		else:
			for bulb in ([-1,1] if lamps.type=="twins" else [0]):
				var pos = lamp+d*bulb
				draw_circle(pos,radius,core)
				draw_circle(pos,radius*0.73,glass)

func point_arrow(p,ang,sz,c,wid):
	var f = Vector2.from_angle(ang)*sz
	var r = f.rotated(PI/2)
	draw_polyline(PackedVector2Array([p+r-f*0.5,p+f*0.5,p-r-f*0.5]),c,wid,true)

func lightning(p,s,col):
	var pts = PackedVector2Array()
	for a in [Vector2(2,-12),Vector2(9,-12),Vector2(2,-2),Vector2(8,-2),Vector2(-5,13),Vector2(-2,3),Vector2(-8,3)]:
		pts.append(p+a*s)
	draw_colored_polygon(pts,col)

func time_text(t):
	if t==null or t<=0 or t==INF: return "--.--"
	var h = roundi(t*100)
	return "%d:%02d.%02d" % [h/6000,(h/100)%60,h%100] if h>=6000 else "%02d.%02d" % [h/100,h%100]

func readable_paint(car):
	var color=Color(car.paint)
	return color.lightened(0.55) if color.get_luminance()<0.26 else color

# Side rails leave the race number, tail lights and headlights exposed.
func draw_plates(car,at:Vector2,zoom:float,plate):
	if not plate.get("kind",0):return
	var kit=preload("res://game/armor.gd").kit(plate)
	var steel=Color(kit.ink).lerp(Color("84452d"),(1.0-plate.hp/100.0)*0.84)
	var size=car.race_size*zoom
	var h=size.y*(0.39+0.065*plate.kind)
	var thick=size.x*(0.10+0.024*plate.kind)
	for side in [-1,1]:
		var x=at.x+side*size.x*0.445-thick*0.5
		var y=at.y-h*0.5
		box(x-zoom,y-zoom,thick+zoom*2,h+zoom*2,INK)
		box(x,y,thick,h,steel)
		box(x,y,thick*0.25,h,steel.lightened(0.38))
		for k in 3:
			var yy=y+(0.25+0.23*k)*h
			line(x,yy+zoom,x+thick,yy-zoom,INK,zoom*1.15)
			if plate.kind==3:line(x,yy+zoom*2,x+thick,yy,RED,zoom)
		if zoom>1.5:
			for k in [0.08,0.92]:
				var bolt=Vector2(x+thick/2,y+h*k)
				draw_circle(bolt,zoom,INK)
				draw_circle(bolt,zoom*0.6,PAPER)
		if plate.hp<=30:line(x,y+h*0.29,x+thick,y+h*0.71,INK,zoom)

# Enamel panels and a battered brass transmitter. Local origin is the hub.
func satellite(at:Vector2,angle:float,zoom:float):
	draw_set_transform(at,angle,Vector2.ONE*zoom)
	box(-42,-4,84,8,INK)
	box(-41,-2,82,3,PAPER)
	for side in [-1,1]:
		var x=side*33-16
		box(x-2,-17,36,34,INK)
		box(x,-15,32,30,TEAL)
		for i in 4:
			for j in 3:box(x+1+8*i,-14+10*j,7,9,SLATE if i+j<4 else Color("346383"))
		box(x,-15,32,2,PAPER)
	box(-14,-17,28,33,INK)
	box(-11,-15,22,27,GOLD)
	box(-10,-13,16,23,RED)
	box(-8,-12,4,21,PAPER)
	line(0,-14,0,-26,INK,4)
	draw_circle(Vector2(0,-25),4,RED)
	draw_arc(Vector2(0,26),16,PI+0.25,TAU-0.25,16,INK,10,true)
	draw_arc(Vector2(0,26),16,PI+0.25,TAU-0.25,16,PAPER,5,true)
	line(0,14,0,26,INK,4)
	draw_circle(Vector2(0,25),3.5,TEAL)
	draw_set_transform(Vector2.ZERO)

func missile_icon(at:Vector2,angle:float,zoom:float,flame:float=0.0):
	draw_set_transform(at,angle,Vector2.ONE*zoom)
	if flame>0:
		line(-13,0,-18-17*flame,0,RED,8)
		line(-13,0,-16-14*flame,0,GOLD,5)
		line(-13,0,-14-10*flame,0,WHITE,2)
	var shape=PackedVector2Array([Vector2(-15,-10),Vector2(-5,-5),Vector2(10,-5),Vector2(20,0),Vector2(10,5),Vector2(-5,5),Vector2(-15,10),Vector2(-13,0),Vector2(-15,-10)])
	draw_colored_polygon(shape,RED)
	draw_polyline(shape,INK,2.6,true)
	box(-10,-4,19,8,PAPER)
	box(-9,2,18,2,FADE)
	box(-5,-4,4,8,INK)
	box(4,-4,3,8,RED)
	draw_set_transform(Vector2.ZERO)

func crosshair(at:Vector2,radius:float,spin:float):
	for i in 4:
		var a=i*PI/2+spin
		var spoke=Vector2.from_angle(a)
		draw_arc(at,radius,a-0.55,a+0.55,12,INK,6,true)
		draw_arc(at,radius,a-0.55,a+0.55,12,RED,3,true)
		draw_line(at+spoke*(radius-6),at+spoke*(radius+6),INK,5,true)
		draw_line(at+spoke*(radius-6),at+spoke*(radius+6),WHITE,2,true)
