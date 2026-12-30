extends Node2D

const Head = preload("res://fonts/barlow-condensed/head.ttf")
const Big = preload("res://fonts/bebas-neue/display.ttf")
const Pen = preload("res://fonts/caveat/ink.ttf")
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
