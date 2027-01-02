extends "res://game/canvas.gd"
const Heat=preload("res://game/heat.gd")
const Cover = preload("res://art/title.webp")
const Trophy = preload("res://art/cars/card5.webp")
const Road = preload("res://game/road.gd")
const PLACE = ["1ST","2ND","3RD","4TH","5TH"]
const DIFF = ["ROOKIE","LOCAL","OUTLAW"]
var g
var w
var m
var u
var center
var p
var shop
var map_cache = {}

func zone(key,x,y,sx,sy):
	g.controls.append([Rect2(x,y,sx,sy),key])

func button(key,title,x,y,sx,sy=74,fill=SLATE,sz=32,tip=""):
	var down = g.pressed.values().has(key)
	var fg = INK if fill in [GOLD,TEAL,PAPER,LILAC] else WHITE
	if down:y+=4
	slab(x,y+5,sx,sy,Color("050d13dc"))
	slab(x,y,sx,sy,fill.lightened(0.15) if down else fill)
	slab(x+1,y,sx-2,2,fill.lightened(0.28))
	if tip!="":
		label(title,x+sx/2,y+sy*0.34,sz,fg,Big,1,sx-26)
		label(tip,x+sx/2,y+sy*0.74,20,fg,Head,1,sx-22)
	elif key in ["prev","next","back"]:
		var v=Vector2(x+sx/2,y+sy/2)
		point_arrow(v,0 if key=="next" else PI,13,fg,5)
	else: label(title,x+sx/2,y+sy*0.5,sz,fg,Big,1,sx-21)
	zone(key,x-3,y-2,sx+6,sy+5)

func bg():
	box(-1000,-600,w+2000,2000,INK)
	image_rect(Cover,0,-50,w,820,Color("365a6142"))
	box(0,0,w,720,Color("091923b5"))
	for i in range(10):
		slab(w-470+i*48,0,22,720,Color("5186850e"),182)
	for i in range(6):
		slab(-130+i*38,0,18,720,Color("38372f36"),182)
	box(0,0,w,5,RED)
	box(0,714,w,6,GOLD)

func header(title,subtitle="",cash=false):
	button("back","",m,24,72,64)
	label(title,m+103,55,56,PAPER,Big,0,540)
	if cash:
		slab(w-m-185,29,185,55,GOLD)
		label("$ %d"%p.cash,w-m-92,55,38,INK,Big,1,165)
		if subtitle!="":label(subtitle,w-m-214,55,24,TEAL,Head,2,345)
	else:label(subtitle,w-m-6,55,24,TEAL,Head,2,490)
	line(m-5,108,w-m,108,SLATE,2)

func portrait(car,x,y,size):
	box(x-4,y-4,size+8,size+8,PAPER)
	box(x,y,size,size,INK)
	var texture=car.portrait
	var ratio=texture.get_width()/float(texture.get_height())
	var sx=size if ratio>=1 else size*ratio
	var sy=size if ratio<=1 else size/ratio
	image_rect(texture,x+(size-sx)/2,y+(size-sy)/2,sx,sy)

func _draw():
	if not g:return
	w=g.screen_w
	m=g.margin+12
	u=w-m*2
	center=w/2
	p=g.profile
	shop=g.garage
	g.controls.clear()
	match g.state:
		"home": home()
		"events": events()
		"garage": garage()
		"bomb_shop": bomb_shop()
		"lineup": lineup_view()
		"custom": custom()
		"race": hud()
		"finish": finish()
		"result": result()
		"help": tutorial()
		"pause": paused()
		"confirm": confirm()
		"options": options()
		_: screens()
	if g.timer>0 and g.state!="race":
		var y=659
		var sx=clampf(Head.get_string_size(g.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+46,210,720)
		slab(center-sx/2,y-22,sx,44,INK)
		label(g.toast,center,y,26,GOLD,Head,1)
	if shop.save_failed:
		label("DEVICE SAVE FAILED",center,17,19,WHITE,Head,1,320,4)
	if g.frame<0.13 and g.state not in ["pause","finish","race"]:
		box(0,0,w,720,Color(0.035,0.06,0.07,0.7-g.frame*5.3))

# The Touchlist screens live in market_view.gd.
func screens():
	pass

func home():
	box(-500,-500,w+1000,1800,INK)
	image_rect(Cover,0,0,w,720)
	# Slow flecks over printed cover art.
	for i in 44:
		var t=fmod(i*0.617+g.clock*(0.08+(i%4)*0.029),1.0)
		var x=fmod((i*131+g.clock*23),w)
		var y=730-t*350
		draw_line(Vector2(x,y),Vector2(x+4+i%7,y-4),Color(1,0.72,0.26,0.65*sin(t*PI)),1.5+i%3,true)
	var left=m+16
	var sx=minf(448,u*0.375)
	for i in 29:box(0,378+i*12,w*0.5-i*3,12,Color(0.02,0.057,0.085,i/47.0))
	slab(left+5,395,sx-10,48,INK)
	label("Built cheap. Driven hard.",left+sx/2,416,37,PAPER,Pen,1,sx-22)
	var bounce=2.4*sin(g.clock*3)
	button("race","LET'S RACE",left,461+bounce,sx,94,GOLD,58)
	flag(left+sx-71,484+bounce,43,36,9)
	point_arrow(Vector2(left+42,508+bounce),0.0,15,INK,5)
	button("garage","GARAGE",left-5,573,sx*0.33,72,TEAL,33)
	button("m_open","TOUCHLIST",left+sx*0.33+13,573,sx*0.36-14,72,LILAC,33)
	button("options","OPTIONS",left+sx*0.69+17,573,sx*0.31-22,72,SLATE,30)
	if not p.mail.is_empty():
		draw_circle(Vector2(left+sx*0.69-3,576),17,INK)
		draw_circle(Vector2(left+sx*0.69-3,576),14,RED)
		label(p.mail.size(),left+sx*0.69-3,576,22,WHITE,Big,1)
	var h=shop.hero()
	if not h.is_empty():
		slab(w-m-288,619,286,82,INK)
		image_rect(h.face,w-m-280,624,72,72)
		label("BEHIND THE WHEEL",w-m-196,641,19,TEAL)
		label(h.short,w-m-196,673,38,PAPER,Big,0,184)
		zone("m_cast",w-m-292,615,294,90)
	if int(p.streak)>=2:
		slab(w-m-268,498,266,46,GOLD)
		label("WIN STREAK   ×%d"%int(p.streak),w-m-135,521,28,INK,Big,1,246)
	label("MUNDY MORNING STUDIOS    /    v"+str(ProjectSettings.get_setting("application/config/version")),left,682,19,PAPER,Head,0,440,3)
	if not p.cup.is_empty():
		slab(w-m-288,556,286,50,INK)
		label("CIRCUIT IN PROGRESS     %d / %d"%[int(p.cup.next)+1,shop.tour_length()],w-m-145,580,24,GOLD,Head,1)

func map_path(t,x,y,sx,sy,display_cars=false):
	if not map_cache.has(t.id):map_cache[t.id]=Road.new(t)
	var road=map_cache[t.id]
	var scale_by=minf(sx/1120.0,sy/438.0)
	var origin=Vector2(x+sx/2,y+sy/2)-Vector2(640,350)*scale_by
	var pts=PackedVector2Array()
	for pt in road.points:pts.append(origin+pt*scale_by)
	pts.append(pts[0])
	draw_polyline(pts,INK,17 if not display_cars else 6,true)
	draw_polyline(pts,PAPER if not display_cars else FADE,8 if not display_cars else 2.0,true)
	if display_cars:
		for i in range(g.heat.cars.size()-1,-1,-1):
			var c=g.heat.cars[i]
			var a=origin+c.p*scale_by
			if i==g.heat.lock_id:crosshair(a,10,g.clock*4.0)
			draw_circle(a,6 if i==0 else 4,INK)
			draw_circle(a,4.5 if i==0 else 2.8,GOLD if i==0 else Color(c.model.paint))
	else:
		for v in t.jumps:
			var d=road.length*v
			var a=origin+road.pos(d)*scale_by
			draw_circle(a,10,INK)
			point_arrow(a,road.tangent(d).angle(),6,GOLD,3)
		flag(pts[0].x-10,pts[0].y-12,21,21,7)

func events():
	bg()
	header("RACE NIGHT","%d-TOWN CIRCUIT"%shop.tour_length() if g.mode==1 else DIFF[p.difficulty]+("   /   HOT STREAK" if p.difficulty>0 and p.streak>=3 and g.mode!=2 else "   /   PRO GRID" if p.difficulty==1 and Heat.veteran(p) and g.mode!=2 else "   /   AUTO GAS"),true)
	var t=g.track()
	var lw=u*0.24
	var x=m+lw+32
	var cw=u*0.48
	var rx=x+cw+34
	var rw=w-m-rx
	var active=g.mode
	var tour=not p.cup.is_empty() and active==1
	for i in 3:
		button(["quick","cup","solo"][i],["QUICK RACE","CIRCUIT","GHOST RUN"][i],m,145+i*120,lw,99,GOLD if i==active else SLATE,39,["3 LAPS  /  5 CARS","%d STOPS  /  POINTS"%shop.tour_length(),"1 LAP  /  PERSONAL BEST"][i])
	if active==1:
		if tour:button("resetcup","RESET TOUR",m,522,lw,60,SLATE,28)
		else:label("Piston Cup",m+lw/2,542,42,GOLD,Pen,1,lw)
	else:
		label("BEST RUN" if active==2 else "FASTEST LAP",m+lw/2,518,21,FADE,Head,1)
		var mark=shop.ghost_key() if active==2 else "lap_"+t.id
		label(time_text(p.best.get(mark,0)),m+lw/2,562,48,TEAL,Big,1)
	box(x,136,cw,433,DARK)
	image_rect(t.panorama,x,136,cw,115)
	box(x,248,cw,5,GOLD)
	if active!=2:
		var ids=g.field_ids()
		slab(x+cw-ids.size()*63-15,180,ids.size()*63+15,65,Color("091821d9"),5)
		for i in ids.size():
			var who=shop.person(ids[i])
			var fx=x+cw-(ids.size()-i)*63
			image_rect(who.face,fx,184,54,54)
			box(fx,238,54,4,Color(who.paint))
			zone("m_call:%d"%shop.cast.find(who),fx-3,180,60,66)
		slab(x+6,215,cw-ids.size()*63-23,31,Color("091821cd"),4)
		label("TAP A RIVAL TO CHALLENGE",x+12,230,19,PAPER,Head,0,cw-ids.size()*63-35)
	label(t.name,x+cw/2,295,51,PAPER,Big,1,cw-52)
	label(t.town+", "+t.state,x+cw/2,335,24,TEAL,Head,1,cw-145)
	map_path(t,x+77,370,cw-154,120)
	if active!=1:
		button("prev","",x+15,396,55,67)
		button("next","",x+cw-70,396,55,67)
	label(t.tag,x+cw/2,536,25,GOLD,Head,1,cw-28)
	var s=minf(224,rw-16)
	var car=shop.active()
	portrait(car,rx+(rw-s)/2,145,s)
	label(car.name,rx+rw/2,409,38,PAPER,Big,1,rw)
	label("#"+car.number+"   /   "+car.tag,rx+rw/2,447,22,readable_paint(car),Head,1,rw)
	button("garage","PIT STOP" if tour else "CHANGE CAR",rx,493,rw,68,SLATE,32)
	if active!=2 and t.has("bounty"):
		label(t.brief,m,620,26,PAPER,Head,0,u*0.59)
		var done = p.bounties.has(t.id)
		label(("BOUNTY WON    /    " if done else "$%d BOUNTY    /    "%Heat.BOUNTY)+t.bounty,m,660,23,TEAL if done else GOLD,Head,0,u*0.59)
	else:label(t.brief,m,641,27,PAPER,Head,0,u*0.59)
	var caption="START RACE" if active==0 else "CHASE GHOST" if active==2 and p.best.has(shop.ghost_key()) else "SET A TIME"
	if active==1:caption="RACE  %d / %d"%[int(p.cup.get("next",0))+1,shop.tour_length()]
	button("go",caption,w-m-u*0.36,598,u*0.36,84,GOLD,47)

func garage():
	bg()
	header("THE BONEYARD","",true)
	var shift=minf(402.0,u-786)
	button("lineup","VIEW LINEUP",m+shift,26,163,57,TEAL,28)
	button("bomb_shop","    AMMO    %d / %d"%[p.bombs,p.missiles],w-m-408,26,187,57,VIOLET,26)
	image_rect(Bomb,w-m-405,32,42,42)
	missile_icon(Vector2(w-m-368,64),-0.9,0.84)
	button("m_open","TOUCHLIST",m+shift+180,26,minf(190,u-shift-607),57,LILAC,28)
	var car=shop.active()
	var lx=m+6
	var sx=336.0
	var mid=lx+sx+38
	var data_width=u*0.30
	var rx=mid+data_width+36
	var right=w-m-rx
	portrait(car,lx,143,sx)
	zone("lineup",lx,143,sx,sx)
	slab(lx+2,127,117,49,GOLD)
	label("#"+car.number,lx+59,151,37,INK,Big,1)
	label(car.name,mid,155,51,PAPER,Big,0,data_width)
	label(car.tag,mid,199,23,readable_paint(car),Head,0,data_width)
	box(mid,228,data_width,108,Color("f9e2b4"))
	box(mid,227,data_width,3,GOLD)
	label("CLASSIFIEDS   /   $%d OBO"%car.price,mid+12,247,18,Color("8d351d"),Head,0,data_width-22)
	var lines=car.ad.split("\n")
	for i in lines.size():label(lines[i],mid+10,277+i*30,29,INK,Pen,0,data_width-19)
	var bolted=shop.mods()
	for i in 3:
		var y=371+i*43
		label(["SPEED","GRIP","SHOVE"][i],mid,y,22,FADE)
		var val=[car.speed,car.bite,car.mass][i]
		var now=val+[bolted.speed/5.4,bolted.grip,bolted.mass/0.076][i]
		var start=mid+91
		var bw=(data_width-90)/13.0
		for k in 13:slab(start+k*bw,y-9,bw-3,19,RED if k<val and k+0.5>now else TEAL if k<val else GOLD if k<now+shop.tune()[i]-0.25 else SLATE,3)
	label("JUNKYARD PARTS",rx,151,37,PAPER,Big,0,right)
	for i in 3:
		var y=190+94*i
		box(rx,y,right,82,DARK)
		label(["HOT CAM","DIRT TIRES","STEEL NOSE"][i],rx+14,y+25,26,PAPER,Head,0,right*0.48)
		var level=shop.tune()[i]
		for k in 3:slab(rx+17+k*34,y+51,29,11,GOLD if k<level else SLATE,2)
		if level>=3:
			label("MAX",rx+right-61,y+42,28,TEAL,Big,1)
		else:
			button("buy"+str(i),"$%d"%shop.price(i),rx+right-111,y+12,97,55,GOLD if p.cash>=shop.price(i) else SLATE,28)
	if not g.locked():
		if p.garage.has(car.id):
			button("personal","USE STOCK" if p.custom else "USE MINE",lx,504,160,57,SLATE,25)
			button("custom","EDIT MINE",lx+181,504,sx-181,57,TEAL,25)
		else:button("custom","+  BUILD MY CAR",lx,504,sx,57,TEAL,28)
	else:label("Car locked for this tour",lx+sx/2,533,26,FADE,Head,1)
	var broken=shop.ride(shop.base().id).faults.size()
	button("m_bench","WORKBENCH",mid,498,data_width-8,64,RED if broken else SLATE,31,"%d REPAIR%s NEEDED"%[broken,"" if broken==1 else "S"] if broken else "POWER RATING  %d"%shop.rating(shop.base().id))
	var plate=shop.plates(car.id)
	button("m_weld","WELD SHOP",rx+5,498,right*0.47-13,64,RED if plate.kind and plate.hp<=25 else LILAC,28,"STEEL %d%%"%plate.hp if plate.kind else "BOMB ARMOR")
	button("back_select","READY",rx+right*0.47+8,498,right*0.53-13,64,GOLD,32)
	var mine=shop.owned_cars()
	var scroll=mine.size()>5
	var slot=(u-(108 if scroll else 0))/mini(5,mine.size())
	if scroll:button("more","MORE",w-m-92,591,88,90,SLATE,25)
	for j in range(g.garage_page*5,mini(mine.size(),g.garage_page*5+5)):
		var i=mine[j]
		var a=shop.car_at(i)
		var x=m+slot*(j%5)
		var selected=i==p.driver
		var locked=g.locked() and not selected
		box(x,591,slot-7,91,GOLD if selected else DARK)
		image_rect(a.portrait,x+4,595,83,83,Color("64626b") if locked else Color.WHITE)
		label("#"+a.number,x+97,617,21,INK if selected else FADE)
		label(a.name,x+96,650,26,INK if selected else PAPER,Big,0,slot-115)
		if not locked:zone("pick"+str(i),x,591,slot-7,91)

func lineup_view():
	bg()
	header("THE LINEUP")
	var locked = g.locked()
	var mine = shop.owned_cars()
	var more = mine.size()>5
	var right = w-m
	if more:
		button("more","MORE",right-104,26,100,57,TEAL,28)
		right-=128
	label("CAR LOCKED FOR THIS TOUR" if locked else "TAP A CAR TO SELECT",right-237,54,23,PAPER,Head,2,258)
	button("lamps","LIGHTS  /  ON" if g.lamps_on else "LIGHTS  /  OFF",right-206,25,198,59,GOLD if g.lamps_on else SLATE,29)
	var start = g.garage_page*5
	var count = mini(5,mine.size()-start)
	var slot = u/count
	var zoom = minf(6.5,(slot-28)/32.0)
	var strip = Color("1b3844").lerp(INK,g.lamp_lift*0.76)
	box(m,130,u,415,strip)
	flag(m,126,u,18,9,FADE)
	for j in count:
		var i = mine[start+j]
		var selected = p.driver==i
		var a = shop.car_at(i)
		var left = m+slot*j
		var mid = left+slot/2
		var x = Vector2(mid,346)
		if selected:
			box(left,144,slot,401,Color("ffca3417"))
		if j:
			for k in 12:box(left-1,158+k*32,2,18,Color("d1dfd747"))
		# Pit stall markings and two strips of tread under each car.
		for side in [-1,1]:
			var outer = mid+side*(slot/2-14)
			var color = GOLD if selected else Color("afc7c580")
			var track_x = mid+side*a.race_size.x*zoom*0.31
			for k in 32:
				slab(track_x-12,153+k*12,24,8,Color("030b152e"),side*3)
			for y in [159,530]:
				line(outer,y,outer-side*25,y,color,4)
				line(outer,y,outer,y+(25 if y==159 else -25),color,4)
		draw_body(a,x+Vector2(5,8),zoom*1.025,Color("00000098"))
		draw_body(a,x,zoom)
		draw_plates(a,x,zoom,shop.plates(a.id))
		headlights(a,x,zoom,g.lamp_lift,minf(111,x.y-a.race_size.y*zoom*0.5-126))
		box(left+3,553,slot-6,123,GOLD if selected else DARK)
		var ink = INK if selected else PAPER
		label("#"+a.number,mid,579,25,INK if selected else readable_paint(a),Head,1,slot-20)
		label(a.name,mid,618,37,ink,Big,1,slot-19)
		label(a.tag,mid,654,19,INK if selected else FADE,Head,1,slot-21)
		if not locked:zone("pick"+str(i),left,144,slot,535)

func paint_bar(index):
	var left=maxf(center-54,m+508)+113
	return Rect2(left,352+index*63,w-m-18-left-21,23)

func custom():
	bg()
	header("BUILD MY CAR","PIT STOP   /   RACE PAUSED" if g.editing_heat else "ONE CUSTOM BUILD PER CHASSIS")
	var a=shop.custom_car
	var rx=maxf(center-54,m+508)
	var width=w-m-rx-18
	var x=m+11
	portrait(a,x,150,316)
	var zoom=minf(231.0/a.race_size.y,143.0/a.race_size.x)
	draw_body(a,Vector2(x+403,270),zoom)
	draw_plates(a,Vector2(x+403,270),zoom,shop.plates(a.id))
	slab(x+334,405,137,57,SLATE)
	label("RACE VIEW",x+402,433,23,WHITE,Head,1)
	label("CAR NAME",rx,139,23,TEAL)
	label("NUMBER",rx+width-120,139,23,TEAL,Head,1)
	button("number_down","-",rx+width-240,162,54,64,SLATE,42)
	button("number_up","+",rx+width-54,162,54,64,SLATE,40)
	label("PAINT",rx,259,23,TEAL)
	label("#"+a.paint.to_upper(),rx+width-2,259,23,PAPER,Head,2)
	var pal=shop.palette
	for i in pal.size():
		var s=width/pal.size()
		var pos=Vector2(rx+s*(i+0.5),302)
		if pal[i]==shop.draft.paint:draw_circle(pos,25,WHITE)
		draw_circle(pos,22,INK)
		draw_circle(pos,19,Color(pal[i]))
		zone("color"+str(i),rx+s*i,276,s,53)
	for i in 3:
		var bar=paint_bar(i)
		var h=shop.hsv
		var cy=bar.get_center().y
		label(["HUE","SATURATION","BRIGHTNESS"][i],rx,cy,20,PAPER,Head,0,101)
		var steps=6 if i==0 else 1
		for j in steps:
			var from=h
			var to=h
			from[i]=float(j)/steps
			to[i]=float(j+1)/steps
			if i==0:
				from.y=1
				from.z=1
				to.y=1
				to.z=1
			elif i==1:
				from.z=1
				to.z=1
			var p1=Color.from_hsv(from.x,from.y,from.z)
			var p2=Color.from_hsv(to.x,to.y,to.z)
			var start=bar.position+Vector2(bar.size.x*j/steps,0)
			var right=Vector2(bar.size.x/steps,0)
			var dy=Vector2(0,bar.size.y)
			draw_polygon(PackedVector2Array([start,start+right,start+right+dy,start+dy]),PackedColorArray([p1,p2,p2,p1]))
		var marker=Vector2(bar.position.x+bar.size.x*h[i],cy)
		draw_circle(marker,19,INK)
		draw_circle(marker,16,PAPER)
		draw_circle(marker,12,Color(a.paint))
		zone("slider"+str(i),bar.position.x-18,cy-29,bar.size.x+36,58)
	if shop.photo:
		button("choose","NEW PHOTO",x+5,496,213,59,TEAL,27)
		button("resetphoto","REMOVE PHOTO",x+244,496,218,59,SLATE,26)
		button("cutout","USE DONOR BODY" if shop.draft.cutout else "RACE THE CUTOUT",x+6,575,455,61,SLATE,26)
		label("Cutouts work best as transparent PNGs with the nose up.",x,666,20,FADE,Head,0,467)
	else:
		button("choose","PICK PHOTO",x+7,500,455,59,SLATE,27)
		label("Use a photo for paint and a garage portrait.",x,595,23,PAPER,Head,0,467)
		label("Or choose a transparent overhead PNG to race it.",x,627,22,FADE,Head,0,467)
		label("Files stay on this device." if not OS.has_feature("ios") else "Save in Files > On My iPhone > Touch Beaters first.",x,661,20,FADE,Head,0,467)
	box(rx,535,width,2,SLATE)
	button("stripe",["STRIPES  /  OFF","TWIN STRIPES","CHECKERS","SLASHES"][a.stripe],rx+5,551,width*0.49-14,50,SLATE,26)
	button("accent","TRIM COLOR",rx+width*0.50+6,551,width*0.50-64,50,SLATE,25)
	slab(rx+width-41,553,37,46,Color(a.accent),4)
	button("save","SAVE & RACE" if g.editing_heat else "SAVE MY CAR",rx+7,618,width-14,66,GOLD,36)

func bomb_shop():
	bg()
	header("AMMO RACK","SHARED BY ALL CARS",true)
	var panel=minf(u-20,1260)
	var left=center-panel/2
	var x=left+panel*0.27
	var width=panel*0.70
	var max_buy=shop.bomb_capacity()
	var cost=g.order*shop.BOMB_PRICE
	var art=left+panel*0.12
	slab(left,134,panel,242,DARK)
	slab(left,134,panel*0.24,242,Color("342354"))
	image_rect(Bomb,art-71,141,142,142)
	label("%02d / 99"%p.bombs,art,313,46,PAPER,Big,1)
	label("BOMBS",art,350,18,LILAC,Head,1)
	label("BLAST    /    $%d EACH"%shop.BOMB_PRICE,x,173,43,LILAC,Big,0,width)
	label("Stall every rival in the purple blast. Reload in 4.5 seconds.",x,215,24,PAPER,Head,0,width)
	var step=width*0.12
	button("less","-",x+6,253,step-14,68,SLATE,43)
	label("%02d"%g.order,x+step*1.5-3,286,43,PAPER,Big,1)
	button("plus","+1",x+2*step+3,253,step-16,68,SLATE,31)
	button("five","+5",x+3*step+3,253,step-16,68,SLATE,31)
	button("max","MAX",x+4*step+3,253,step-13,68,SLATE,28)
	var buy="BUY  %d    /    $%d"%[g.order,cost] if max_buy else "RACK FULL" if p.bombs==shop.BOMB_LIMIT else "NEED $%d"%shop.BOMB_PRICE
	button("purchase",buy,x+5*step+14,253,width-5*step-16,68,GOLD if max_buy else SLATE,32)
	var fact="AFTER PURCHASE    %d BOMBS    /    $%d LEFT"%[p.bombs+g.order,p.cash-cost]
	label(fact if max_buy else "Pick up purple bombs for free on the track.",x,351,21,FADE,Head,0,width)
	slab(left,397,panel,244,DARK)
	slab(left,397,panel*0.24,244,Color("58291f"))
	satellite(Vector2(art-10,458),-0.3,1.55)
	missile_icon(Vector2(art+28,521),0.66,2.35,0.8)
	label("%d / %d"%[p.missiles,shop.MISSILE_LIMIT],art,581,45,PAPER,Big,1)
	label("MISSILES",art,617,18,GOLD,Head,1)
	label("SATELLITE MISSILE",x,440,45,GOLD,Big,0,width)
	label("Locks onto the race leader anywhere on the track.",x,485,25,PAPER,Head,0,width)
	label("Tap MISSILE when trailing. One hit per heat. Steel softens the blow.",x,517,22,FADE,Head,0,width)
	var full=p.missiles>=shop.MISSILE_LIMIT
	var msg="RACK FULL" if full else "BUY MISSILE    /    $%d"%shop.MISSILE_PRICE
	button("missile_order",msg,x+5,551,width*0.54,65,GOLD if shop.missile_capacity() else SLATE,30)
	var balance=p.cash-shop.MISSILE_PRICE
	var tip="$%d LEFT AFTER PURCHASE"%balance if balance>=0 else "NEED $%d MORE"%-balance
	label("READY TO RACE" if full else tip,x+width,584,22,TEAL if balance>=0 or full else FADE,Head,2,width*0.41)
	label("No target, no charge. A lost lock refunds your missile.",center,677,23,FADE,Head,1,panel)

func hud():
	var h=g.heat
	var c=h.player
	var track=h.road.spec
	var lap=mini(c.lap+1,h.laps)
	# A low opaque instrument bar keeps the entire bend visible above the thumbs.
	box(0,0,w,73,Color("07131eec"))
	box(0,72,w,3,RED)
	slab(m,5,128,63,GOLD)
	if h.solo:
		label("SOLO" if g.demo.is_empty() else "TEST",m+63,36,43,INK,Big,1)
	else:
		label(PLACE[h.rank-1],m+44,36,45,INK,Big,1)
		label("/ %d"%h.cars.size(),m+97,38,27,INK,Head,1)
	label("LAP",m+160,36,23,FADE)
	label("%d / %d"%[lap,h.laps],m+210,36,38,PAPER,Big)
	line(m+302,14,m+302,57,SLATE,2)
	label(time_text(h.time),m+326,36,37,PAPER,Big)
	var message=g.toast if g.timer>0 else track.town+"   /   "+track.state
	var danger=false
	for other in h.cars:
		if other.fuse>0 and h.in_range(c,other):danger=true
	label("BLAST! GET CLEAR" if danger else message,center+16,36,31,RED if danger else GOLD,Big,1,minf(248,u-842))
	if not h.solo and c.plate.kind:
		label("HITS  %02d"%c.hits,w-m-305,21,20,WHITE,Head,1,113)
		label("STEEL %d%%"%c.plate.hp,w-m-305,48,21,TEAL if c.plate.hp>30 else RED,Head,1,113)
	else:label("HITS  %02d"%c.hits,w-m-305,36,25,WHITE,Head,1,115)
	button("zoom","WIDE" if p.zoom else "CLOSE",w-m-220,9,114,51,SLATE,24)
	slab(w-m-75,8,77,54,SLATE)
	for i in 2:box(w-m-49+i*16,22,8,27,PAPER)
	zone("pause",w-m-84,0,104,79)
	var hunt=g.chase_line()
	if hunt!="":
		slab(m,82,minf(520,u*0.42),34,INK)
		label(hunt,m+minf(520,u*0.42)*0.5,99,22,GOLD,Head,1,minf(500,u*0.4))
	if g.chain>=3 and h.time<g.chain_until:
		slab(w-m-188,82,176,34,GOLD)
		label("CHAIN ×%d"%g.chain,w-m-100,99,24,INK,Big,1)
	box(0,606,w,114,Color("081923ef"))
	box(0,606,w,3,Color("446775"))
	var bx=m-2
	var cw=clampf(u*0.132,136.0,191)
	for i in 2:
		var x=bx+i*(cw+14)
		var key="left" if i==0 else "right"
		var down=g.held(key)
		slab(x,611,cw,94,GOLD if down else SLATE,8)
		slab(x,611,cw,3,GOLD if down else FADE,8)
		point_arrow(Vector2(x+cw*0.5,657),PI if i==0 else 0,22,INK if down else PAPER,10)
		zone(key,x-7,588,cw+14,131)
	var boost_x=w-m-192
	var drift_x=boost_x-154
	slab(drift_x,612,133,91,RED if g.held("drift") else SLATE)
	label("DRIFT",drift_x+66,658,35,WHITE,Big,1)
	zone("drift",drift_x-12,582,157,138)
	var ready=c.boost>=0.999
	slab(boost_x,612,194,91,TEAL if c.nitro>0 else GOLD if ready else SLATE)
	lightning(Vector2(boost_x+34,654),1.56,INK if ready or c.nitro>0 else FADE)
	label("BOOST",boost_x+118,646,39,INK if ready or c.nitro>0 else FADE,Big,1)
	for i in 3:
		slab(boost_x+58+i*38,674,33,11,INK,2)
		if c.boost>i:
			slab(boost_x+60+i*38,676,maxf(0.2,29*minf(1,c.boost-i)),7,RED if ready else TEAL,1)
	zone("nitro",boost_x-9,580,222,140)
	var bomb_x=drift_x if h.solo else drift_x-165
	if not h.solo:
		var loaded=c.stun<=0 and h.bombs>0 and h.blast_wait<=0 and g.countdown<=0
		var armed=loaded and h.target_count()>0
		slab(bomb_x,612,144,91,VIOLET if armed else SLATE)
		slab(bomb_x,612,144,4,LILAC if armed else FADE)
		image_rect(Bomb,bomb_x+8,630,48,48,WHITE if loaded else FADE)
		label("%02d"%h.bombs,bomb_x+99,644,37,WHITE,Big,1)
		label("%.1fs"%h.blast_wait if h.blast_wait>0 else "BLAST",bomb_x+96,677,23,PAPER if armed else FADE,Head,1)
		if h.blast_wait>0:box(bomb_x-6,696,143*(1.0-h.blast_wait/h.BLAST_DELAY),5,LILAC)
		zone("detonate",bomb_x-11,588,163,132)
	# Keep both thumb clusters in place. The middle instrument shrinks on
	# narrow phones and yields to a target indicator in close camera mode.
	var instruments=bx+cw*2+22
	var edge=bomb_x-12
	if not h.solo:
		var size=clampf(edge-instruments-140,108,147)
		edge-=size+12
		var x=edge+7
		var live=h.lock_id>=0
		var why=h.launch_block()
		var armed=why=="" and g.countdown<=0
		var tint=RED if armed else DARK if live else SLATE
		slab(x,612,size,91,tint)
		slab(x,612,size,4,GOLD if live or armed else FADE)
		if live:
			crosshair(Vector2(x+size*0.5,642),17,g.clock*4.0)
			label("%.1f"%[h.flight/60.0],x+size/2,642,20,GOLD,Big,1)
			label(h.cars[h.lock_id].model.driver,x+size/2,680,22,GOLD,Head,1,size-10)
			box(x-4,696,size*(1.0-float(h.flight)/h.FLIGHT_TICKS),5,GOLD)
		else:
			missile_icon(Vector2(x+size*0.34,645),-0.78,1.34)
			label("%d"%h.missiles,x+size*0.72,644,36,PAPER,Big,1)
			label("USED" if h.struck else "MISSILE",x+size*0.5,678,23,WHITE if armed else FADE,Head,1,size-8)
		zone("launch",x-8,588,size+12,132)
	var cx=(instruments+edge)*0.5
	var space=minf(226,edge-instruments-10)
	if p.zoom:map_path(track,cx-space/2,621,space,77,true)
	elif space<185:
		label("%03d"%roundi(c.v.length()*0.37),cx,644,42,WHITE,Big,1,space)
		label("MPH",cx,681,20,FADE,Head,1)
	else:
		label("%03d"%roundi(c.v.length()*0.37),cx-7,651,53,WHITE,Big,2)
		label("MPH",cx+3,654,23,FADE)
		for i in 17:
			slab(cx-space/2+i*space/17,682,space/17-3,9,SLATE if c.v.length()/23.0<=i else (RED if i>10 else TEAL),2)
	if g.countdown>0 or h.time<0.52:
		var text=str(ceili(g.countdown)) if g.countdown>0 else "GO!"
		var sc=1+0.12*fposmod(g.countdown,1.0)
		var y=307 if not track.has("crossings") else 217
		var launch=g.countdown>0 and g.countdown<=0.34
		slab(center-69,y-60,138,123,GOLD if launch else INK,14)
		label(text,center,y,int(108*sc),INK if launch else TEAL if g.countdown<=0 else GOLD,Big,1,133)
		if g.countdown>0:
			slab(center-177,y+72,354,39,INK)
			label("TAP BOOST NOW!" if launch else "BOOST ON GOLD FOR A FREE LAUNCH",center,y+91,22,GOLD if launch else WHITE,Head,1)
	elif c.wrong>0.22:
		label("WRONG WAY",center,210,52,GOLD,Big,1,320,9)

func dim():
	box(0,0,w,720,Color("06121fcd"))

func tutorial():
	dim()
	slab(center-462,63,924,588,DARK,12)
	flag(center-202,89,404,22,11)
	label("RUBBING IS RACING",center,165,68,GOLD,Big,1)
	var lines=[
		["STEER","Auto gas is on. Tap left or right to turn the car."],
		["DRIFT","Hold to brake and slide. Release to power out."],
		["BOOST","Hit rivals, land jumps or grab a bolt. Tap to spend one bar."],
		["BLAST","Grab purple bombs. Blast first or escape a rival’s red ring."],
		["MISSILE","When trailing, tap to hit the leader. Restock at Garage → Ammo."],
		["VIEW","Tap CLOSE to follow your car or WIDE to see the whole track."]]
	for i in lines.size():
		var y=218+i*52
		slab(center-397,y-25,126,50,SLATE)
		label(lines[i][0],center-334,y,29,TEAL,Big,1)
		label(lines[i][1],center-240,y,26,PAPER,Head,0,626)
	label("Steering assist helps you hold a line. Turn it off in Options.",center,515,23,FADE,Head,1)
	button("helpdone","DROP THE FLAG",center-207,550,414,76,GOLD,41)

func paused():
	dim()
	if not g.demo.is_empty():
		label("TEST DRIVE",center,168,79,GOLD,Big,1,510,7)
		button("resume","RESUME",center-210,259,420,76,GOLD,36)
		button("retry","RESTART LAP",center-210,359,420,76,TEAL,36)
		button("quit","RETURN THE KEYS",center-210,459,420,76,SLATE,36)
		return
	label("RED FLAG",center,142,91,GOLD,Big,1,510,7)
	for i in 5:
		button(["resume","custom","retry","options","quit"][i],["RESUME","PAINT & NUMBER","FORFEIT" if g.mode==3 else "RESTART HEAT","OPTIONS","FORFEIT & LEAVE" if g.mode==3 else "LEAVE HEAT"][i],center-210,208+i*92,420,72,GOLD if i==0 else TEAL if i==1 else SLATE,36)

func confirm():
	bg()
	label("RESET THIS CIRCUIT?",center,215,72,WHITE,Big,1)
	label("The current standings will be lost. Your cars, cash and parts stay.",center,316,30,PAPER,Head,1)
	button("back_select","KEEP RACING",center-365,427,329,85,TEAL,38)
	button("confirmed","RESET",center+36,427,329,85,RED,38)

func finish():
	box(0,0,w,720,Color("09182180"))
	var shift=pow(maxf(0,1-g.frame*4.5),3)*w
	flag(center-356-shift,248,712,25,13)
	flag(center-356+shift,435,712,25,13)
	slab(center-352,270,704,164,INK,18)
	if not g.demo.is_empty():
		label("TEST LAP   /   "+time_text(g.heat.time),center,344,86,GOLD,Big,1,655)
	else:label(("NEW BEST!" if g.record else "TIME IN!") if g.heat.solo else PLACE[g.heat.rank-1]+" PLACE",center,344,112,GOLD,Big,1)

func result():
	bg()
	var h=g.heat
	var is_cup=g.mode==1
	var title=("CIRCUIT CHAMP!" if g.champ else "CIRCUIT COMPLETE") if g.tour_done else ("GHOST RUN" if h.solo else ("GRUDGE SETTLED" if h.rank==1 else "GRUDGE LOST") if g.mode==3 else PLACE[h.rank-1]+" AT "+h.road.spec.town)
	if g.mode==3 and g.duel.get("pack",false):
		title=PLACE[h.rank-1]+"   /   BET "+("WON" if g.won_stake else "LOST")
	header(title,"+$%d   /   RACE PURSE"%(h.coins+(Heat.CUP_PRIZE if g.champ else 0)),true)
	var pic=354
	var x=m+8
	var right=x+pic+53
	var room=w-m-right
	if g.tour_done and g.champ:
		image_rect(Trophy,x,138,pic,pic)
	else:portrait(h.player.model,x,140,pic)
	slab(x+7,473,pic-14,48,GOLD)
	label("GOLDEN PISTON   /   +$%d"%Heat.CUP_PRIZE if g.champ else h.player.model.name,x+pic/2,496,30,INK,Big,1)
	if h.solo:
		label("NEW PERSONAL BEST" if g.record else "GHOST RUN",right,176,47,GOLD,Big)
		label(time_text(h.time),right,284,125,PAPER,Big)
		label("BEST ON THIS CHASSIS     "+time_text(p.best.get(shop.ghost_key(),0)),right,388,30,TEAL)
		label("First ghost on this car and course pays $12. Beat your best time.",right,460,27,FADE,Head,0,room)
	else:
		label("CIRCUIT POINTS" if is_cup else "FINISH ORDER",right,151,28,TEAL)
		label("HEAT   /   PTS" if is_cup else "HITS    /    TIME",right+room-14,151,23,FADE,Head,2)
		for i in h.results.size():
			var entry=g.standings[i] if is_cup else h.results[i]
			var a=entry.car if is_cup else entry.model
			var you=a.racer=="you"
			var y=184+i*62
			box(right,y,room,55,SLATE if you else DARK)
			box(right,y,7,55,Color(a.paint))
			label(str(i+1),right+35,y+28,33,GOLD if you else PAPER,Big,1)
			label(a.driver+"   /   #"+a.number+" "+a.name,right+72,y+28,30,GOLD if you else WHITE,Big,0,room-282)
			var string=("P%d     /     %d"%[entry.place+1,entry.points]) if is_cup else ("%d     /     "%entry.hits+time_text(entry.finish))
			label(string,right+room-17,y+28,26,PAPER,Head,2)
		if g.verdict!="" and h.results.size()>2:
			label(g.verdict,right,515,28,GOLD if g.won_stake else RED,Big,0,room)
		elif g.verdict!="":
			label(g.verdict,right,340,40,GOLD if h.rank==1 else RED,Big,0,room)
			var rival=shop.person(g.duel.who)
			image_rect(rival.face,right,372,122,122)
			label('"%s"'%(rival.lose if h.rank==1 else rival.win),right+146,430,34,PAPER,Pen,0,room-150)
		elif g.bounty:
			label("BOUNTY WON    /    "+h.road.spec.bounty+"    +$%d"%Heat.BOUNTY,right,515,22,GOLD,Head,0,room)
		elif not is_cup:
			var other=h.results[0].model if not h.results[0].model.racer=="you" else h.results[1].model
			var who=shop.person(other.racer)
			label("%s:  %s"%[who.short,who.win if h.rank>1 else who.lose],right,517,27,PAPER,Pen,0,room)
	var stats="TIME  "+time_text(h.time)+"    LAP  "+time_text(h.best)+"    HITS  %d    JUMPS  %d"%[h.player.hits,h.player.jumps]
	if not h.solo:
		stats+="    BLASTS TAKEN  %d"%h.player.blasted
		if h.struck:stats+="    DIRECT HIT"
		if h.player.plate.kind:stats+="    STEEL  %d%%"%h.player.plate.hp
		if h.rank==1 and int(p.streak)>=2:
			stats="STREAK ×%d    "%int(p.streak)+stats
		elif g.broke_from>=2:
			stats="STREAK SNAPPED    "+stats
		if g.chain_peak>=3:
			stats+="    CHAIN ×%d"%g.chain_peak
	label(stats,m+7,561,25,WHITE,Head,0,u*0.78)
	if g.record and not h.solo:label("NEW TRACK BEST!",w-m-5,561,27,GOLD,Head,2)
	button("quit","RACE NIGHT",m,604,u*0.19,76,SLATE,31)
	button("garage","PIT STOP",m+u*0.21,604,u*0.18,76,TEAL,31)
	button("m_open","TOUCHLIST",m+u*0.41,604,u*0.22,76,LILAC,33,"%d IN THE MAILBOX"%p.mail.size() if not p.mail.is_empty() else "NEW ADS POSTED")
	var again="RACE AGAIN"
	if not h.solo and g.mode!=1 and g.mode!=3:
		if h.rank==1 and int(p.streak)>=1: again="KEEP THE STREAK"
		elif g.broke_from>=2: again="GET IT BACK"
	button("go","NEXT TOWN" if is_cup and not g.tour_done else "NEW TOUR" if is_cup else "MOVE ON" if g.mode==3 else again,m+u*0.65,604,u*0.35,76,GOLD,34)

func options():
	bg()
	header("OPTIONS","%d RACES    /    %d WINS    /    %d HITS    /    %d CUPS"%[p.starts,p.wins,p.hits,p.trophies])
	var keys=["difficulty","assist","zoom","audio","music","buzz"]
	var labels=["RIVAL PACE","STEERING ASSIST","CAMERA","ENGINE & EFFECTS","MUSIC","HAPTICS"]
	for i in 6:
		var y=145+(i%3)*123
		var x=m+(u/2+15)*int(i/3)
		var ww=u/2-17
		var key=keys[i]
		var option=(DIFF[p.difficulty]+("  /  LOCKED" if g.options_from=="pause" else "")) if i==0 else ("CLOSE" if p.zoom else "WIDE") if i==2 else "ON" if p[key] else "OFF"
		box(x,y,ww,98,DARK)
		label(labels[i],x+21,y+49,32,PAPER,Big,0,ww*0.52)
		button(key,option,x+ww*0.58,y+15,ww*0.38,65,TEAL if p[key] or i==0 else SLATE,32)
	label("AUTO GAS    /    LEFT + RIGHT TO STEER    /    HOLD DRIFT TO BRAKE    /    TAP BOOST TO SPEND ONE BAR",center,541,24,PAPER,Head,1,u)
	label("Rookie pays 72%   /   Local pays 100%   /   Outlaw pays 125%      •      Change rival pace between races.",center,582,22,FADE,Head,1,u)
	button("back_select","DONE",center-165,614,330,65,GOLD,35)
