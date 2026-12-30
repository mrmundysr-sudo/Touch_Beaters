extends "res://game/canvas.gd"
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
	var fg = INK if fill in [GOLD,TEAL,PAPER] else WHITE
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
		"lineup": lineup_view()
		"custom": custom()
		"race": hud()
		"finish": finish()
		"result": result()
		"help": tutorial()
		"pause": paused()
		"confirm": confirm()
		"options": options()
	if g.timer>0 and g.state!="race":
		var y=659
		var sx=clampf(Head.get_string_size(g.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x+46,210,720)
		slab(center-sx/2,y-22,sx,44,INK)
		label(g.toast,center,y,26,GOLD,Head,1)
	if shop.save_failed:
		label("DEVICE SAVE FAILED",center,17,19,WHITE,Head,1,320,4)
	if g.frame<0.13 and g.state not in ["pause","finish","race"]:
		box(0,0,w,720,Color(0.035,0.06,0.07,0.7-g.frame*5.3))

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
	button("garage","GARAGE",left-5,573,sx*0.54,72,TEAL,35)
	button("options","OPTIONS",left+sx*0.54+13,573,sx*0.46-18,72,SLATE,34)
	label("MUNDY MORNING STUDIOS    /    v"+str(ProjectSettings.get_setting("application/config/version")),left,682,19,PAPER,Head,0,440,3)
	if not p.cup.is_empty():
		slab(w-m-288,617,286,50,INK)
		label("CIRCUIT IN PROGRESS     %d / %d"%[int(p.cup.next)+1,shop.tracks.size()],w-m-145,641,24,GOLD,Head,1)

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
	header("RACE NIGHT","FIVE-TOWN CIRCUIT" if g.mode==1 else DIFF[p.difficulty]+"   /   AUTO GAS",true)
	var t=g.track()
	var lw=u*0.24
	var x=m+lw+32
	var cw=u*0.48
	var rx=x+cw+34
	var rw=w-m-rx
	var active=g.mode
	var tour=not p.cup.is_empty() and active==1
	for i in 3:
		button(["quick","cup","solo"][i],["QUICK RACE","CIRCUIT","GHOST RUN"][i],m,145+i*120,lw,99,GOLD if i==active else SLATE,39,["3 LAPS  /  5 CARS","5 STOPS  /  POINTS","1 LAP  /  PERSONAL BEST"][i])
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
	label("#"+car.number+"   /   "+car.tag,rx+rw/2,447,22,Color(car.paint),Head,1,rw)
	button("garage","PIT STOP" if tour else "CHANGE CAR",rx,493,rw,68,SLATE,32)
	if active!=2 and t.has("bounty"):
		label(t.brief,m,620,26,PAPER,Head,0,u*0.59)
		var done = p.bounties.has(t.id)
		label(("BOUNTY WON    /    " if done else "$200 BOUNTY    /    ")+t.bounty,m,660,23,TEAL if done else GOLD,Head,0,u*0.59)
	else:label(t.brief,m,641,27,PAPER,Head,0,u*0.59)
	var caption="START RACE" if active==0 else "CHASE GHOST" if active==2 and p.best.has(shop.ghost_key()) else "SET A TIME"
	if active==1:caption="RACE  %d / %d"%[int(p.cup.get("next",0))+1,shop.tracks.size()]
	button("go",caption,w-m-u*0.36,598,u*0.36,84,GOLD,47)

func garage():
	bg()
	header("THE BONEYARD","PIT STOP" if g.locked() else "ALL RIDES READY",true)
	button("lineup","VIEW LINEUP",m+402,26,182,57,TEAL,29)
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
	label(car.tag,mid,199,23,Color(car.paint),Head,0,data_width)
	box(mid,228,data_width,108,Color("f9e2b4"))
	box(mid,227,data_width,3,GOLD)
	label("CLASSIFIEDS   /   $%d OBO"%car.price,mid+12,247,18,Color("8d351d"),Head,0,data_width-22)
	var lines=car.ad.split("\n")
	for i in lines.size():label(lines[i],mid+10,277+i*30,29,INK,Pen,0,data_width-19)
	for i in 3:
		var y=371+i*43
		label(["SPEED","GRIP","SHOVE"][i],mid,y,22,FADE)
		var val=[car.speed,car.bite,car.mass][i]
		var start=mid+91
		var bw=(data_width-90)/13.0
		for k in 13:slab(start+k*bw,y-9,bw-3,19,TEAL if k<val else GOLD if k<val+shop.tune()[i] else SLATE,3)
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
	label("Parts stay with this chassis",mid+data_width/2,535,23,FADE,Head,1,data_width)
	button("back_select","READY",rx+6,498,right-12,64,GOLD,34)
	var scroll=shop.cars.size()>5
	var slot=(u-(108 if scroll else 0))/mini(5,shop.cars.size())
	if scroll:button("more","MORE",w-m-92,591,88,90,SLATE,25)
	for i in range(g.garage_page*5,mini(shop.cars.size(),g.garage_page*5+5)):
		var a=shop.cars[i]
		var x=m+slot*(i%5)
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
	var more = shop.cars.size()>5
	var right = w-m
	if more:
		button("more","MORE",right-104,26,100,57,TEAL,28)
		right-=128
	label("CAR LOCKED FOR THIS TOUR" if locked else "TAP A CAR TO SELECT",right-237,54,23,PAPER,Head,2,258)
	button("lamps","LIGHTS  /  ON" if g.lamps_on else "LIGHTS  /  OFF",right-206,25,198,59,GOLD if g.lamps_on else SLATE,29)
	var start = g.garage_page*5
	var count = mini(5,shop.cars.size()-start)
	var slot = u/count
	var zoom = minf(6.5,(slot-28)/32.0)
	var strip = Color("1b3844").lerp(INK,g.lamp_lift*0.76)
	box(m,130,u,415,strip)
	flag(m,126,u,18,9,FADE)
	for j in count:
		var i = start+j
		var selected = p.driver==i
		var a = shop.active() if selected else shop.cars[i]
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
		headlights(a,x,zoom,g.lamp_lift,minf(111,x.y-a.race_size.y*zoom*0.5-126))
		box(left+3,553,slot-6,123,GOLD if selected else DARK)
		var ink = INK if selected else PAPER
		label("#"+a.number,mid,579,25,INK if selected else Color(a.paint),Head,1,slot-20)
		label(a.name,mid,618,37,ink,Big,1,slot-19)
		label(a.tag,mid,654,19,INK if selected else FADE,Head,1,slot-21)
		if not locked:zone("pick"+str(i),left,144,slot,535)

func custom():
	bg()
	header("BUILD MY CAR","ONE CUSTOM BUILD PER CHASSIS")
	var a=shop.custom_car
	var rx=maxf(center-54,m+508)
	var width=w-m-rx-18
	var x=m+16
	var pal=shop.palette
	portrait(a,x,150,316)
	draw_body(a,Vector2(x+402,267),minf(224.0/a.race_size.y,143.0/a.race_size.x))
	slab(x+332,405,139,57,SLATE)
	label("RACE VIEW",x+402,433,24,WHITE,Head,1)
	label("PAINT   /   #"+a.number,rx,242,25,TEAL,Head)
	for i in pal.size():
		var s=width/10.0
		var pos=Vector2(rx+s*(i+0.5),291)
		if pal[i]==shop.draft.paint and not shop.draft.cutout:draw_circle(pos,26,WHITE)
		draw_circle(pos,22,INK)
		draw_circle(pos,19,Color(pal[i]))
		zone("color"+str(i),rx+s*i,257,s,65)
	button("choose","PICK PHOTO",rx+6,341,width*0.47,64,TEAL,30)
	if shop.photo:
		button("resetphoto","REMOVE PHOTO",rx+width*0.53,341,width*0.46,64,SLATE,29)
		button("cutout","USE PHOTO PAINT" if shop.draft.cutout else "RACE THE CUTOUT",rx+6,429,width-10,59,GOLD if shop.draft.cutout else SLATE,27)
	else:
		label("Choose a JPG, PNG or WebP from this device.",rx,447,24,PAPER,Head,0,width)
		label("Files stay on this device.",rx,477,22,FADE,Head,0,width)
	label("Your photo supplies the paint and garage portrait.",x,526,24,PAPER,Head,0,u-40)
	label("For a custom race sprite, use a transparent PNG with the nose pointing up.",x,560,23,FADE,Head,0,u-40)
	if OS.has_feature("ios"):label("First copy an image into Files > On My iPhone > Touch Beaters.",x,607,21,TEAL,Head,0,u*0.58)
	label("Base   /   "+shop.base().name,x,653,28,TEAL)
	button("save","SAVE MY CAR",w-m-340,605,340,75,GOLD,39)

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
		label("SOLO",m+63,36,43,INK,Big,1)
	else:
		label(PLACE[h.rank-1],m+44,36,45,INK,Big,1)
		label("/ 5",m+97,38,27,INK,Head,1)
	label("LAP",m+160,36,23,FADE)
	label("%d / %d"%[lap,h.laps],m+210,36,38,PAPER,Big)
	line(m+302,14,m+302,57,SLATE,2)
	label(time_text(h.time),m+326,36,37,PAPER,Big)
	label(g.toast if g.timer>0 else track.town+"   /   "+track.state,center+16,36,31,GOLD,Big,1,248)
	label("HITS  %02d"%c.hits,w-m-305,36,25,WHITE,Head,1,115)
	button("zoom","WIDE" if p.zoom else "CLOSE",w-m-220,9,114,51,SLATE,24)
	slab(w-m-75,8,77,54,SLATE)
	for i in 2:box(w-m-49+i*16,22,8,27,PAPER)
	zone("pause",w-m-84,0,104,79)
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
	var cx=(bx+cw*2+14+drift_x)/2
	if p.zoom:map_path(track,cx-100,621,200,77,true)
	else:
		label("%03d"%roundi(c.v.length()*0.37),cx-7,651,53,WHITE,Big,2)
		label("MPH",cx+3,654,23,FADE)
		for i in 17:
			slab(cx-113+i*13,682,10,9,SLATE if c.v.length()/23.0<=i else (RED if i>10 else TEAL),2)
	if g.countdown>0 or h.time<0.52:
		var text=str(ceili(g.countdown)) if g.countdown>0 else "GO!"
		var sc=1+0.12*fposmod(g.countdown,1.0)
		var y=307 if track.id!="peanut" else 217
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
		["VIEW","Tap CLOSE to follow your car or WIDE to see the whole track."]]
	for i in 4:
		var y=254+i*67
		slab(center-397,y-25,126,50,SLATE)
		label(lines[i][0],center-334,y,29,TEAL,Big,1)
		label(lines[i][1],center-240,y,26,PAPER,Head,0,626)
	label("Steering assist helps you hold a line. Turn it off in Options.",center,515,23,FADE,Head,1)
	button("helpdone","DROP THE FLAG",center-207,550,414,76,GOLD,41)

func paused():
	dim()
	label("RED FLAG",center,142,91,GOLD,Big,1,510,7)
	for i in 4:
		button(["resume","retry","options","quit"][i],["RESUME","RESTART HEAT","OPTIONS","LEAVE HEAT"][i],center-210,228+i*103,420,80,GOLD if i==0 else SLATE,38)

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
	label(("NEW BEST!" if g.record else "TIME IN!") if g.heat.solo else PLACE[g.heat.rank-1]+" PLACE",center,344,112,GOLD,Big,1)

func result():
	bg()
	var h=g.heat
	var is_cup=g.mode==1
	var title=("CIRCUIT CHAMP!" if g.champ else "CIRCUIT COMPLETE") if g.tour_done else ("GHOST RUN" if h.solo else PLACE[h.rank-1]+" AT "+h.road.spec.town)
	header(title,"+$%d   /   RACE PURSE"%(h.coins+(500 if g.champ else 0)),true)
	var pic=354
	var x=m+8
	var right=x+pic+53
	var room=w-m-right
	if g.tour_done and g.champ:
		image_rect(Trophy,x,138,pic,pic)
	else:portrait(h.player.model,x,140,pic)
	slab(x+7,473,pic-14,48,GOLD)
	label("GOLDEN PISTON   /   +$500" if g.champ else h.player.model.name,x+pic/2,496,30,INK,Big,1)
	if h.solo:
		label("NEW PERSONAL BEST" if g.record else "GHOST RUN",right,176,47,GOLD,Big)
		label(time_text(h.time),right,284,125,PAPER,Big)
		label("BEST ON THIS CHASSIS     "+time_text(p.best.get(shop.ghost_key(),0)),right,388,30,TEAL)
		label("Your quickest run here is saved as a ghost.",right,460,27,FADE)
	else:
		label("CIRCUIT POINTS" if is_cup else "FINISH ORDER",right,151,28,TEAL)
		label("HEAT   /   PTS" if is_cup else "HITS    /    TIME",right+room-14,151,23,FADE,Head,2)
		for i in h.results.size():
			var entry=g.standings[i] if is_cup else h.results[i]
			var a=entry.car if is_cup else entry.model
			var you=a.id==h.player.model.id
			var y=184+i*62
			box(right,y,room,55,SLATE if you else DARK)
			box(right,y,7,55,Color(a.paint))
			label(str(i+1),right+35,y+28,33,GOLD if you else PAPER,Big,1)
			label("#"+a.number+"   "+a.name+("   /   YOU" if you else ""),right+72,y+28,30,GOLD if you else WHITE,Big,0,room-282)
			var string=("P%d     /     %d"%[entry.place+1,entry.points]) if is_cup else ("%d     /     "%entry.hits+time_text(entry.finish))
			label(string,right+room-17,y+28,26,PAPER,Head,2)
		if g.bounty:
			label("BOUNTY WON    /    "+h.road.spec.bounty+"    +$200",right,515,22,GOLD,Head,0,room)
		elif not is_cup:label("Unfinished cars ranked by distance at the flag.",right,515,20,FADE)
	label("TIME   "+time_text(h.time)+"       BEST LAP   "+time_text(h.best)+"       HITS   %d       JUMPS   %d"%[h.player.hits,h.player.jumps],m+7,561,27,WHITE,Head,0,u*0.73)
	if g.record and not h.solo:label("NEW TRACK BEST!",w-m-5,561,27,GOLD,Head,2)
	button("quit","RACE NIGHT",m,604,u*0.26,76,SLATE,33)
	button("garage","PIT STOP",m+u*0.29,604,u*0.27,76,TEAL,33)
	button("go","NEXT TOWN" if is_cup and not g.tour_done else "NEW TOUR" if is_cup else "RACE AGAIN",m+u*0.59,604,u*0.41,76,GOLD,42)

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
		var option=DIFF[p.difficulty] if i==0 else ("CLOSE" if p.zoom else "WIDE") if i==2 else "ON" if p[key] else "OFF"
		box(x,y,ww,98,DARK)
		label(labels[i],x+21,y+49,32,PAPER,Big,0,ww*0.52)
		button(key,option,x+ww*0.58,y+15,ww*0.38,65,TEAL if p[key] or i==0 else SLATE,32)
	label("AUTO GAS    /    LEFT + RIGHT TO STEER    /    HOLD DRIFT TO BRAKE    /    TAP BOOST TO SPEND ONE BAR",center,541,24,PAPER,Head,1,u)
	label("Contact, jumps and lightning bolts fill the boost tank.",center,582,23,FADE,Head,1)
	button("back_select","DONE",center-165,614,330,65,GOLD,35)
