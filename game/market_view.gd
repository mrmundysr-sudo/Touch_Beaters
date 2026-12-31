extends "res://game/interface.gd"
# Touchlist, the trade table, the workbench and the driver roster.

const Icons = preload("res://art/market/parts.webp")
const AD = Color("f9e2b4")
const RUST = Color("8d351d")
const FX = {"speed":"SPEED","grip":"GRIP","mass":"SHOVE","launch":"LAUNCH","nitro":"BOOST","land":"LANDING","mud":"MUD"}
var d
var mk

func screens():
	d=g.dealer
	mk=d.market
	match g.state:
		"touchlist":touchlist()
		"listing":listing()
		"workbench":workbench()
		"cast":roster()

func icon(slot,x,y,s,tint=Color.WHITE):
	var i=shop.SLOTS.find(slot)
	draw_texture_rect_region(Icons,Rect2(x,y,s,s),Rect2((i%3)*256+1,(i/3)*256+1,254,254),tint)

func arrow(key,x,y,sx,sy,left):
	button(key,"",x,y,sx,sy,SLATE)
	point_arrow(Vector2(x+sx/2,y+sy/2),PI if left else 0.0,11,WHITE,5)

func para(text,x,y,width,sz,color,font=Head,gap=0,most=9):
	var row=""
	var n=0
	if gap==0:gap=sz*1.16
	for word in str(text).split(" "):
		var next=word if row=="" else row+" "+word
		if row!="" and font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>width:
			label(row,x,y+n*gap,sz,color,font)
			n+=1
			if n>=most:return y+n*gap
			row=word
		else:row=next
	label(row,x,y+n*gap,sz,color,font)
	return y+(n+1)*gap

func mug(c,x,y,s,frame=PAPER):
	box(x-3,y-3,s+6,s+6,frame)
	image_rect(c.face,x,y,s,s)

func meter(x,y,width,amount,color):
	box(x,y,width,9,INK)
	box(x+1,y+1,(width-2)*clampf(amount,0,1),7,color)

func cond_color(n):
	return TEAL if n>=75 else GOLD if n>=50 else RED

func fx_text(a):
	var out=[]
	var k=shop.part_power(a)
	for key in shop.parts[a.id].fx:
		var v=shop.parts[a.id].fx[key]*k
		var text="%.1f"%absf(v/5.4) if key=="speed" else "%.1f"%absf(v) if key=="grip" else "%.1f"%absf(v/0.076) if key=="mass" else "%d%%"%roundi(absf(v)*100.0)
		out.append(("+" if v>=0 else "-")+text+" "+FX[key])
	return "    ".join(out)

func picture(a,x,y,s):
	if a.kind=="car":image_rect(shop.cars[shop.index_of(a.id)].portrait,x,y,s,s)
	else:
		box(x,y,s,s,Color("173340"))
		icon(shop.parts[a.id].slot,x+s*0.05,y+s*0.05,s*0.9)

func tile(a,x,y,sx,sy,on,key):
	box(x,y,sx,sy,GOLD if on else DARK)
	picture(a,x+5,y+5,sy-10)
	var fg=INK if on else PAPER
	label(mk.item_name(a),x+sy+4,y+sy*0.33,25,fg,Big,0,sx-sy-10)
	label("WORTH $%d"%mk.value(a),x+sy+4,y+sy*0.68,19,fg if on else TEAL,Head,0,sx-sy-10)
	if key!="":zone(key,x,y,sx,sy)

# ---- classifieds -------------------------------------------------------

func touchlist():
	bg()
	header("TOUCHLIST","AD NIGHT %d"%int(p.market.night),true)
	label("local junk, honestly described",m+318,66,30,LILAC,Pen,0,300)
	var tw=(u-40)/5.0
	for i in 5:
		var name=d.TABS[i]
		var text=["CARS","PARTS","SELL","TRADE","MAIL"][i]
		if name=="mail" and not p.mail.is_empty():text+="  (%d)"%p.mail.size()
		button("m_tab:%d"%i,text,m+i*(tw+10),120,tw,52,GOLD if d.tab==name else SLATE,30)
	match d.tab:
		"cars":car_ads()
		"parts":part_ads()
		"sell":sell()
		"trade":trade()
		"mail":mail()

func ticker(y):
	box(m-5,y,u+10,43,Color("07131ec9"))
	slab(m+4,y+5,92,33,RED,5)
	label("HEARD IT",m+50,y+21,22,WHITE,Big,1,84)
	var text="Post an ad, dodge a lemon, or race for pink slips. New ads after every race."
	if not p.news.is_empty():text="     /     ".join(p.news.slice(0,3))
	label(text,m+114,y+21,22,PAPER,Head,0,u-126)

func car_ads():
	var list=mk.ads("car")
	var cw=(u-28)/3.0
	for i in mini(6,list.size()):
		var a=list[i]
		var c=shop.cars[shop.index_of(a.id)]
		var x=m+(i%3)*(cw+14)
		var y=190+(i/3)*218
		var down=g.pressed.values().has("m_ad:%d"%i)
		box(x+4,y+5,cw,205,Color("050d13aa"))
		box(x,y,cw,205,WHITE if down else AD)
		box(x,y,cw,4,TEAL if p.owned.has(a.id) else GOLD)
		var s=147
		image_rect(c.portrait,x+9,y+13,s,s)
		slab(x+17,y+140,s-16,36,INK,4)
		label("$%d"%a.price,x+9+s/2,y+159,34,GOLD,Big,1)
		var tx=x+s+22
		var room=cw-s-30
		label(c.name,tx,y+30,33,INK,Big,0,room)
		label(c.tag,tx,y+57,18,RUST,Head,0,room)
		label(mk.grade(a),tx,y+85,23,INK,Head,0,room)
		label("%d KNOWN PROBLEM%s"%[a.faults.size(),"" if a.faults.size()==1 else "S"],tx,y+109,18,RUST,Head,0,room)
		label("PWR %d"%shop.rating(a.id,{"faults":a.faults,"parts":a.parts},[0,0,0]),tx,y+133,20,INK,Head,0,room)
		if p.owned.has(a.id):label("YOU OWN ONE",tx,y+158,19,Color("0c7268"),Head,0,room)
		elif a.price<a.was:label("PRICE DROP",tx,y+158,19,Color("b3231a"),Head,0,room)
		else:label(shop.tracks[int(a.town)].town,tx,y+158,18,Color("6b5a3c"),Head,0,room)
		label(mk.line(a),x+12,y+187,25,INK,Pen,0,cw-22)
		zone("m_ad:%d"%i,x,y,cw,205)
	ticker(638)

func part_ads():
	var list=mk.ads("part")
	var cw=(u-36)/4.0
	for i in mini(12,list.size()):
		var a=list[i]
		var part=shop.parts[a.id]
		var x=m+(i%4)*(cw+12)
		var y=190+(i/4)*146
		var down=g.pressed.values().has("m_ad:%d"%i)
		box(x+3,y+4,cw,134,Color("050d13aa"))
		box(x,y,cw,134,WHITE if down else AD)
		box(x,y,86,134,Color("173340"))
		icon(part.slot,x+3,y+10,80)
		label("$%d"%a.price,x+43,y+112,28,GOLD,Big,1,80)
		label(part.name,x+96,y+23,25,INK,Big,0,cw-104)
		label(d.market.copy.slot_names[shop.SLOTS.find(part.slot)],x+96,y+47,17,RUST)
		label(fx_text(a),x+96,y+72,20,INK,Head,0,cw-104)
		label("%d%% LEFT IN IT"%a.cond,x+96,y+96,18,INK,Head,0,cw-104)
		meter(x+96,y+113,cw-110,a.cond/100.0,cond_color(a.cond))
		zone("m_ad:%d"%i,x,y,cw,134)
	ticker(638)

func listing():
	var a=d.ad
	if a==null:return
	bg()
	var car=a.kind=="car"
	var who=mk.seller(a)
	header("USED CAR" if car else "USED PART","POSTED IN "+shop.tracks[int(a.town)].town,true)
	var s=316.0
	var x=m+6
	box(x-4,138,s+8,s+8,PAPER)
	picture(a,x,142,s)
	slab(x+8,475,s-16,50,GOLD)
	label("$%d"%a.price,x+s/2,500,46,INK,Big,1)
	label("WAS $%d"%a.was if a.price<a.was else "OR BEST OFFER" if not a.firm else "FIRM",x+s/2,544,21,TEAL,Head,1,s)
	var mid=x+s+36
	var mw=u*0.34
	label(mk.item_name(a),mid,156,48,PAPER,Big,0,mw)
	box(mid,186,mw,104,AD)
	box(mid,185,mw,3,GOLD)
	label(who[0],mid+12,205,20,RUST,Head,0,mw-24)
	para(d.say,mid+12,235,mw-24,29,INK,Pen,27,2)
	var y=316
	if car:
		var c=shop.cars[shop.index_of(a.id)]
		label(c.tag+"    /    #"+c.number,mid,y,21,FADE,Head,0,mw)
		for i in 3:
			var v=[c.speed,c.bite,c.mass][i]
			label(["SPEED","GRIP","SHOVE"][i],mid,y+28+i*23,19,FADE)
			for k in 10:slab(mid+74+k*(mw-80)/10.0,y+21+i*23,(mw-80)/10.0-4,14,TEAL if k<v else SLATE,2)
		y+=108
		label("KNOWN PROBLEMS" if not a.faults.is_empty() else "NO KNOWN PROBLEMS",mid,y,23,GOLD)
		for i in mini(6,a.faults.size()):
			var f=shop.faults[a.faults[i]]
			label(f.name,mid,y+28+i*25,21,PAPER,Head,0,mw-80)
			label("FIX $%d"%shop.fix_cost(a.id,a.faults[i]),mid+mw,y+28+i*25,20,RED,Head,2)
		if not a.parts.is_empty():label("INCLUDES "+shop.parts[a.parts.values()[0].id].name,mid,592,20,TEAL,Head,0,mw)
	else:
		var part=shop.parts[a.id]
		para(part.note,mid,y,mw,25,FADE,Head,28,2)
		label("%d%% LEFT IN IT"%a.cond,mid,y+66,22,PAPER)
		meter(mid,y+84,mw,a.cond/100.0,cond_color(a.cond))
		para(fx_text(a),mid,y+118,mw,25,TEAL,Head,30,2)
		var on=shop.ride(shop.base().id).parts.get(part.slot)
		box(mid,y+186,mw,2,SLATE)
		label("ON YOUR "+shop.active().name+" NOW",mid,y+208,19,FADE,Head,0,mw)
		label("STOCK" if on==null else shop.parts[on.id].name+"    %d%%"%on.cond,mid,y+235,24,PAPER,Head,0,mw)
		if on!=null:label(fx_text(on),mid,y+262,20,FADE,Head,0,mw)
	var rx=mid+mw+36
	var rw=w-m-rx
	var why=mk.reason(a)
	button("m_buy",("BUY FOR PARTS" if car and p.owned.has(a.id) else "BUY IT")+"   $%d"%a.price if why=="" else why,rx,142,rw,82,GOLD if why=="" else SLATE,38)
	if a.firm:
		box(rx,244,rw,118,DARK)
		label("PRICE IS FIRM",rx+rw/2,302,32,FADE,Big,1,rw-20)
	else:
		label("MAKE AN OFFER",rx,252,24,TEAL)
		for i in 3:
			var sx=(rw-20)/3.0
			button("m_offer:%d"%i,"$%d"%snappedi(int(a.price*mk.OFFERS[i]),5),rx+i*(sx+10),272,sx,82,SLATE,31,["POLITE","CHEEKY","LOWBALL"][i])
	if car:
		if a.seen:
			box(rx,382,rw,66,DARK)
			label("INSPECTED. NO SURPRISES LEFT",rx+rw/2,415,24,TEAL,Head,1,rw-20)
		else:button("m_inspect","KICK THE TIRES   $%d"%mk.INSPECT,rx,382,rw,66,TEAL,30)
		para("Sellers forget to mention things. Looking first is cheaper than finding out." if not p.owned.has(a.id) else "You already own one. Buying this strips two parts to your shelf.",rx,478,rw,22,FADE,Head,26,4)
	else:para("Buy it, then bolt it on at the Workbench. Two tries at haggling before a seller digs in.",rx,398,rw,22,FADE,Head,26,4)
	ticker(638)

# ---- selling -----------------------------------------------------------

func sell():
	var list=d.items()
	var lw=u*0.64
	var cw=(lw-10)/2.0
	var pages=maxi(1,ceili(list.size()/8.0))
	var at=d.page%pages
	label("YOUR STUFF",m,205,27,PAPER,Big)
	if pages>1:button("m_more","MORE  %d/%d"%[at+1,pages],m+lw-140,187,140,37,TEAL,22)
	if list.is_empty():para("Nothing to sell yet. Buy parts, trade with rivals or strip a junker. Your last car and a tour car can't be sold.",m,254,lw-20,26,FADE,Head,31)
	for i in range(at*8,mini(list.size(),at*8+8)):
		var j=i-at*8
		tile(list[i],m+(j%2)*(cw+10),232+(j/2)*66,cw,60,d.pick==i,"m_pick:%d"%i)
	var rx=m+lw+26
	var rw=w-m-rx
	var a=d.item(list,d.pick)
	box(rx,190,rw,303,DARK)
	if a!=null:
		label(mk.item_name(a),rx+rw/2,216,31,GOLD,Big,1,rw-24)
		label("WORTH ABOUT $%d"%mk.value(a),rx+rw/2,245,20,FADE,Head,1,rw-20)
		for i in 3:
			var sx=(rw-40)/3.0
			button("m_step:%d"%i,"$%d"%mk.ask(a,i),rx+10+i*(sx+10),266,sx,78,GOLD if d.step==i else SLATE,28,["QUICK","FAIR","DREAMER"][i])
		label("Sells after a race %d%% of the time"%roundi(mk.ODDS[d.step]*100),rx+rw/2,366,20,PAPER,Head,1,rw-20)
		button("m_post","POST THE AD",rx+12,386,rw*0.56-14,60,TEAL,28)
		button("m_scrap","SCRAP $%d"%mk.scrap_price(a),rx+rw*0.56+6,386,rw*0.44-18,60,SLATE,24)
		label("Scrap pays right now",rx+rw/2,470,18,FADE,Head,1,rw-20)
	else:label("PICK SOMETHING",rx+rw/2,340,28,FADE,Big,1)
	var ads=p.market.mine
	label("YOUR ADS   %d / %d"%[ads.size(),mk.AD_LIMIT],m,521,24,PAPER,Big)
	var sx=(u-50)/6.0
	for i in 6:
		var x=m+i*(sx+10)
		box(x,540,sx,86,DARK)
		if i<ads.size():
			label(mk.item_name(ads[i]),x+sx/2,558,21,PAPER,Big,1,sx-12)
			label("$%d"%ads[i].price,x+8,597,26,GOLD,Big,0,sx*0.4)
			button("m_pull:%d"%i,"PULL",x+sx*0.48,576,sx*0.46,42,SLATE,20)
		else:label("OPEN",x+sx/2,583,20,SLATE.lightened(0.2),Head,1)
	ticker(642)

# ---- trades ------------------------------------------------------------

func side(a,x,y,width,title,key,empty,theirs):
	label(title,x+width/2,y,26,TEAL,Big,1,width)
	box(x,y+20,width,250,AD if a!=null else DARK)
	if a!=null:
		picture(a,x+width/2-74,y+30,148)
		label(mk.item_name(a),x+width/2,y+202,29,INK,Big,1,width-20)
		if a.kind=="part":
			label(fx_text(a),x+width/2,y+229,19,RUST,Head,1,width-16)
			label("%d%% LEFT"%a.cond,x+width/2,y+252,18,INK,Head,1)
		else:label("WORTH ABOUT $%d"%(mk.rival_car_value(d.who) if theirs else mk.value(a)),x+width/2,y+232,20,RUST,Head,1,width-16)
	else:para(empty,x+24,y+126,width-46,25,FADE,Head,30,4)
	arrow("m_%s:-1"%key,x,y+282,width/2-6,54,true)
	arrow("m_%s:1"%key,x+width/2+6,y+282,width/2-6,54,false)

func trade():
	var c=shop.person(d.who)
	if c.is_empty():return
	var r=shop.rival(d.who)
	var sw=u*0.285
	var a=d.my_side()
	var b=d.their_side()
	side(a,m,202,sw,"YOU GIVE","mine","Just cash. Tap an arrow to offer a part or a car.",false)
	side(b,w-m-sw,202,sw,c.short+" GIVES","theirs","Nothing but money. You're selling.",true)
	var x=m+sw+24
	var cw=u-sw*2-48
	arrow("m_who:-1",x,192,54,128,true)
	arrow("m_who:1",x+cw-54,192,54,128,false)
	mug(c,x+72,194,124,[RED,RED,PAPER,GOLD,TEAL][clampi(d.mood+2,0,4)])
	var tx=x+212
	var tw=cw-212-66
	label(c.short,tx,209,34,GOLD,Big,0,tw)
	label("CARRIES $%d"%r.cash,tx,239,20,PAPER,Head,0,tw)
	label("WANTS "+mk.copy.slot_names[shop.SLOTS.find(c.taste)],tx,264,19,TEAL,Head,0,tw)
	label(["FED UP","ANNOYED","WARY","NEUTRAL","FRIENDLY","A PAL","FAMILY"][clampi(int(r.mood)+3,0,6)],tx,290,19,LILAC,Head,0,tw)
	box(x,336,cw,64,AD)
	para('"%s"'%d.say,x+14,356,cw-28,27,INK,Pen,24,2)
	var cash=d.cash
	label("STRAIGHT SWAP" if cash==0 else "YOU ADD $%d"%cash if cash>0 else "THEY ADD $%d"%-cash,x+cw/2,425,32,GOLD if cash>=0 else TEAL,Big,1,cw)
	var bw=(cw-30)/4.0
	for i in 4:button("m_cash:%d"%[-100,-10,10,100][i],["-100","-10","+10","+100"][i],x+i*(bw+10),446,bw,54,SLATE,25)
	button("m_even","WHAT WOULD IT TAKE?",x,512,cw,48,TEAL,25)
	button("m_shake","SHAKE ON IT",m+sw+24,572,cw,60,GOLD,36)
	label("Rivals pay extra for the kind of part they want.",m+sw/2,592,18,FADE,Head,1,sw)
	label("What you trade away can come back and race you.",w-m-sw/2,592,18,FADE,Head,1,sw)
	ticker(648)

# ---- mail --------------------------------------------------------------

func letter(m_):
	var c=shop.person(m_.who)
	if m_.kind=="duel":
		var t=shop.tracks[int(m_.track)]
		if m_.pink:return "PINK SLIPS at %s. Your %s against my %s. One on one, three laps."%[t.name,shop.active().name,shop.cars[shop.index_of(shop.rival(m_.who).car)].name]
		return "%s  $%d says I beat you at %s. One on one, three laps."%[c.call,m_.stake,t.name]
	var mine=mk.find(mk.my_items(),m_.want)
	var theirs=mk.find(mk.their_items(m_.who),m_.give)
	if mine==null:return "That deal is off."
	var text="I'll give you "
	if theirs!=null:text+="my %s (%d%%)"%[mk.item_name(theirs),theirs.cond]
	if m_.cash<0:text+=(" plus " if theirs!=null else "")+"$%d"%-int(m_.cash)
	text+=" for your %s."%mk.item_name(mine)
	if m_.cash>0:text+=" You add $%d."%m_.cash
	return text

func mail():
	if p.mail.is_empty():
		label("NO MAIL",center,340,58,PAPER,Big,1)
		label("Rivals write with offers and call-outs after races.",center,392,27,FADE,Head,1)
	for i in mini(5,p.mail.size()):
		var e=p.mail[i]
		var c=shop.person(e.who)
		var y=188+i*88
		var duel=e.kind=="duel"
		box(m,y,u,80,DARK)
		box(m,y,6,80,RED if duel and e.pink else GOLD if duel else TEAL)
		mug(c,m+14,y+8,64)
		label(c.short,m+94,y+20,27,GOLD,Big,0,150)
		label("PINK SLIPS" if duel and e.pink else "GRUDGE MATCH" if duel else "TRADE OFFER",m+94,y+44,18,RED if duel else TEAL,Head,0,140)
		label("LAST CALL" if e.life<=1 else "%d RACES LEFT"%int(e.life),m+94,y+64,16,FADE,Head,0,140)
		para(letter(e),m+252,y+27,u-252-318,24,PAPER,Head,27,2)
		button("m_accept:%d"%i,"RACE" if duel else "DEAL",w-m-300,y+11,160,56,GOLD,30)
		button("m_toss:%d"%i,"PASS",w-m-130,y+11,116,56,SLATE,28)
	ticker(642)

# ---- workbench ---------------------------------------------------------

func workbench():
	bg()
	var car=shop.active()
	var r=shop.ride(shop.base().id)
	header("WORKBENCH",car.name,true)
	var s=218.0
	portrait(car,m+6,140,s)
	var px=m+s+30
	var lw=u*0.40
	label("PWR",px,152,24,FADE)
	label(str(shop.rating(shop.base().id)),px,196,72,GOLD,Big)
	label("STOCK %d"%shop.rating(shop.base().id,{"faults":[],"parts":{}},[0,0,0]),px,240,21,FADE)
	label("WORTH $%d"%shop.car_value(shop.base().id),px,268,21,TEAL)
	var h=shop.hero()
	if not h.is_empty():
		label(h.perk_name,px,306,24,LILAC,Head,0,lw-s-34)
		para(h.perk_text,px,330,lw-s-34,18,FADE,Head,20,2)
	label("REPAIRS",m,392,30,PAPER,Big)
	if r.faults.is_empty():label("Nothing broken. That you know of.",m,430,29,TEAL,Pen,0,lw)
	for i in mini(5,r.faults.size()):
		var f=shop.faults[r.faults[i]]
		var cost=shop.fix_cost(shop.base().id,r.faults[i])
		var y=412+i*56
		box(m,y,lw,51,DARK)
		label(f.name,m+14,y+16,22,PAPER,Head,0,lw-150)
		label('"%s"'%f.say,m+14,y+37,17,FADE,Head,0,lw-150)
		button("m_fix:%d"%i,"FIX $%d"%cost,m+lw-122,y+4,112,41,GOLD if p.cash>=cost else SLATE,23)
	var rx=m+lw+30
	var rw=w-m-rx
	var cw=(rw-20)/3.0
	for i in 6:
		var slot=shop.SLOTS[i]
		var x=rx+(i%3)*(cw+10)
		var y=136+(i/3)*134
		var on=r.parts.get(slot)
		var hot=d.slot==i
		box(x,y,cw,126,GOLD if hot else DARK)
		box(x+3,y+3,cw-6,120,Color("1b3844") if hot else DARK)
		icon(slot,x+cw/2-34,y+24,68,Color.WHITE if on!=null else Color("7f959caa"))
		label(mk.copy.slot_names[i],x+10,y+16,18,TEAL)
		label("STOCK" if on==null else shop.parts[on.id].name,x+cw/2,y+104,20,FADE if on==null else PAPER,Head,1,cw-14)
		if on!=null:label("%d%%"%on.cond,x+cw-10,y+16,18,PAPER,Head,2)
		zone("m_slot:%d"%i,x,y,cw,126)
	var fitted=r.parts.get(shop.SLOTS[d.slot])
	label("ON YOUR SHELF",rx,424,30,PAPER,Big)
	label("%d / %d"%[p.shelf.size(),shop.SHELF_LIMIT],rx+152,425,21,FADE)
	if fitted!=null:button("m_strip","TAKE OFF",rx+rw-126,406,126,38,SLATE,22)
	var list=d.bench_list()
	var pages=maxi(1,ceili(list.size()/3.0))
	var at=d.bench_page%pages
	if pages>1:button("m_more","MORE",rx+rw-240,406,100,38,TEAL,21)
	if list.is_empty():
		para("No spare %s on the shelf. Shop for one on Touchlist or trade a rival for theirs."%mk.copy.slot_names[d.slot].to_lower(),rx,472,rw-10,25,FADE,Head,30,3)
	for i in range(at*3,mini(list.size(),at*3+3)):
		var a=list[i]
		var y=452+(i-at*3)*56
		box(rx,y,rw,51,DARK)
		label(shop.parts[a.id].name+"    %d%%"%a.cond,rx+14,y+16,22,PAPER,Head,0,rw-140)
		label(fx_text(a),rx+14,y+37,18,TEAL,Head,0,rw-140)
		button("m_fit:%d"%i,"BOLT ON",rx+rw-116,y+4,108,41,GOLD,22)
	button("m_open","SHOP TOUCHLIST",rx,628,rw*0.55-8,56,TEAL,28)
	button("back_select","DONE",rx+rw*0.55+8,628,rw*0.45-8,56,GOLD,30)

# ---- drivers -----------------------------------------------------------

func roster():
	bg()
	header("PICK YOUR DRIVER","TWO FROM EVERY TOWN ON THE TOUR")
	var s=minf(112.0,(u*0.5-40)/5.0)
	for i in shop.cast.size():
		var c=shop.cast[i]
		var x=m+4+int(i/2)*(s+10)
		var y=158+(i%2)*(s+48)
		var on=d.face==i
		if i%2==0:label(shop.tracks[int(i/2)].town,x+s/2,140,17,TEAL,Head,1,s+4)
		mug(c,x,y,s,GOLD if on else SLATE)
		label(c.short,x+s/2,y+s+20,24,GOLD if on else PAPER,Big,1,s)
		if p.hero==c.id:
			slab(x+6,y+s-24,s-12,21,TEAL,3)
			label("YOU",x+s/2,y+s-13,18,INK,Head,1)
		zone("m_face:%d"%i,x-4,y-4,s+8,s+44)
	var who=shop.cast[d.face]
	var t=shop.tracks[int(d.face/2)]
	var rx=m+5*(s+10)+26
	var rw=w-m-rx
	var f=190.0
	mug(who,rx+4,140,f)
	var tx=rx+f+24
	var tw=rw-f-24
	label(who.name,tx,158,44,GOLD,Big,0,tw)
	label("%s, %s    /    %d"%[t.town,t.state,int(who.age)],tx,194,21,TEAL,Head,0,tw)
	label(who.job,tx,219,21,PAPER,Head,0,tw)
	box(tx,238,tw,92,Color("2d204d"))
	box(tx,238,5,92,LILAC)
	label(who.perk_name,tx+18,257,27,LILAC,Big,0,tw-26)
	para(who.perk_text,tx+18,284,tw-30,21,PAPER,Head,24,2)
	var y=para(who.bio,rx,362,rw,22,PAPER,Head,27,6)
	para('"%s"'%who.quote,rx,minf(y+12,548),rw,32,GOLD,Pen,30,2)
	var stock=shop.cars[shop.index_of(who.car)]
	box(m,474,5*(s+10)-6,104,DARK)
	image_rect(stock.portrait,m+6,480,92,92)
	label("USUALLY DRIVES",m+114,496,18,FADE)
	label(stock.name,m+114,524,31,PAPER,Big,0,5*(s+10)-130)
	label("Race against them and it's what they'll bring. Play as them and every car in your garage is yours.",m+114,554,17,FADE,Head,0,5*(s+10)-130)
	para("Switch drivers any time between tours. Garage, cash and parts stay with you.",m,616,u*0.55,22,FADE,Head,27,2)
	button("m_hero","RACE AS "+who.short,w-m-u*0.36,598,u*0.36,84,GOLD,44)
