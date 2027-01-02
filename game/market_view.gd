extends "res://game/interface.gd"
# Touchlist, the trade table, the workbench and the driver roster.

const WeldArt=preload("res://art/market/steel.webp")
const Armor=preload("res://game/armor.gd")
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
		"catalog":catalog()
		"workbench":workbench()
		"cast":roster()
		"weld":weld_shop()
		"rivals":rival_board()
		"watchlist":watchlist()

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
	header("TOUCHLIST","NIGHT %d"%int(p.market.night),true)
	var head_room=minf(472.0,u-644)
	button("m_catalog","CATALOG",m+319,29,head_room*0.43,52,TEAL,26)
	var available=p.watch.filter(func(key):return mk.watch_deal(key)!=null).size()
	button("m_watchlist","WATCH LIST"+("   %d / %d"%[available,p.watch.size()] if not p.watch.is_empty() else ""),m+335+head_room*0.43,29,head_room*0.57,52,LILAC if available else SLATE,26)
	var tw=(u-50)/6.0
	for i in 6:
		var name=d.TABS[i]
		var text=["CARS","PARTS","SELL","TRADE","MAIL","CHALLENGE"][i]
		if name=="mail" and not p.mail.is_empty():text+="  (%d)"%p.mail.size()
		button("m_tab:%d"%i,text,m+i*(tw+10),120,tw,52,GOLD if d.tab==name else SLATE,30)
	match d.tab:
		"cars":car_ads()
		"parts":part_ads()
		"sell":sell()
		"trade":trade()
		"mail":mail()
		"challenge":challenge()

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
		if mk.watched(a):label("WATCHING  /  "+("PRICE DROP" if a.price<a.was else shop.tracks[int(a.town)].town),tx,y+158,19,RUST,Head,0,room)
		elif p.owned.has(a.id):label("YOU OWN ONE",tx,y+158,19,Color("0c7268"),Head,0,room)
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
		var tag="WATCHING" if mk.watched(a) else shop.tracks[int(a.town)].town if a.id in mk.LOCAL_PARTS.values() else ""
		label(mk.copy.slot_names[shop.SLOTS.find(part.slot)]+("   /   "+tag if tag else ""),x+96,y+47,17,RUST,Head,0,cw-103)
		label(fx_text(a),x+96,y+72,20,INK,Head,0,cw-104)
		label("%d%% LEFT IN IT"%a.cond,x+96,y+96,18,INK,Head,0,cw-104)
		meter(x+96,y+113,cw-110,a.cond/100.0,cond_color(a.cond))
		zone("m_ad:%d"%i,x,y,cw,134)
	ticker(638)

# The buyer's guide works even on a sold-out night. Tap a model to see
# its factory setup, then jump straight to the least expensive matching ad.
func catalog():
	bg()
	var car=d.catalog_slot<0
	var items=d.catalog()
	var at=d.focus/12
	var pages=ceili(items.size()/12.0)
	var selected=items[d.focus]
	var a=mk.watch_deal(mk.watch_key(selected))
	header("CATALOG","%d CARS   /   %d PARTS"%[shop.cars.size(),shop.parts.size()],true)
	var tw=(u-72)/7.0
	for i in 7:
		var title="CARS" if i==0 else mk.copy.slot_names[i-1]
		button("m_section:%d"%(i-1),title,m+3+i*(tw+12),121,tw,52,GOLD if d.catalog_slot==i-1 else SLATE,26)
	var lw=u*0.555
	var cw=(lw-20)/3.0
	for i in range(at*12,mini(items.size(),at*12+12)):
		var item=items[i]
		var stock=shop.cars[shop.index_of(item.id)] if car else shop.parts[item.id]
		var x=m+(i%3)*(cw+10)
		var y=195+(i%12/3)*100
		var on=d.focus==i
		var posted=mk.watch_deal(mk.watch_key(item))
		box(x,y,cw,90,GOLD if on else DARK)
		var edge=minf(80,cw*0.41)
		picture(item,x+5,y+45-edge/2,edge)
		var tx=x+edge+11
		var width=cw-edge-17
		var ink=INK if on else WHITE
		var tint=INK if on else TEAL
		label(("#"+stock.number if car else "$%d"%stock.price),tx,y+19,20,ink,Head,0,width)
		label(stock.name,tx,y+45,24,ink,Big,0,width)
		var tag="ON SALE" if posted!=null else "WATCHING" if mk.watched(item) else "OWNED" if car and p.owned.has(stock.id) else "NO AD"
		label(tag,tx,y+71,18,tint if posted!=null or on or mk.watched(item) else FADE,Head,0,width)
		if mk.watched(item):box(x,y,5,90,LILAC)
		zone("m_focus:%d"%i,x,y,cw,90)
	if pages>1:
		arrow("m_sheet:-1",m+7,613,74,58,true)
		arrow("m_sheet:1",m+lw-80,613,74,58,false)
		label("PAGE  %d / %d    •    NEWEST FIRST"%[at+1,pages],m+lw/2,641,24,PAPER,Head,1,lw-190)
	else:label("FACTORY RATINGS   /   TAP A PART TO COMPARE",m+lw/2,639,22,FADE,Head,1,lw)
	var x=m+lw+21
	var rw=u-lw-21
	var mid=x+rw/2
	box(x,195,rw,393,DARK)
	box(x,195,rw,4,RED)
	label(mk.item_name(selected),x+15,230,42,PAPER,Big,0,rw-148)
	var stock=shop.cars[shop.index_of(selected.id)] if car else shop.parts[selected.id]
	slab(x+rw-112,210,98,40,GOLD,5)
	label("$%d"%stock.price,x+rw-63,229,29,INK,Big,1,88)
	if car:
		var edge=minf(239,rw*0.53)
		portrait(stock,x+18,271,edge)
		var pos=Vector2(x+edge+(rw-edge)/2+5,382)
		var zoom=minf(3.6,194.0/stock.race_size.y)
		draw_body(stock,pos+Vector2(6,7),zoom,Color("060e15"))
		draw_body(stock,pos,zoom)
		label(stock.tag,mid,536,26,TEAL,Head,1,rw-17)
		label("SPEED %d    /    GRIP %d    /    SHOVE %d"%[stock.speed,stock.bite,stock.mass],mid,565,22,PAPER,Head,1,rw-20)
	else:
		var size=minf(168,rw*0.37)
		picture(selected,x+14,267,size)
		var tx=x+size+30
		var width=rw-size-46
		label("AT 100% CONDITION",tx,284,20,TEAL,Head,0,width)
		para(fx_text(selected),tx,321,width,24,PAPER,Head,27,3)
		var stop=mk.LOCAL_PARTS.find_key(stock.id)
		if stop!=null:
			var town=shop.tracks.filter(func(t):return t.id==stop)[0].town
			label("RACE IN "+town,tx,412,21,GOLD,Head,0,width)
		para(stock.note,x+18,462,rw-36,26,PAPER,Pen,28,2)
		var fitted=shop.ride(shop.base().id).parts.get(stock.slot)
		label("FITTED   /   "+("STOCK" if fitted==null else shop.parts[fitted.id].name+"  %d%%"%fitted.cond),x+17,532,21,FADE,Head,0,rw-30)
		if fitted!=null:label(fx_text(fitted),x+17,564,21,TEAL,Head,0,rw-30)
	var bw=(rw-20)/(3 if car else 2)
	button("m_pin","UNWATCH" if mk.watched(selected) else "+ WATCH",x+4,608,bw-4,66,LILAC if mk.watched(selected) else SLATE,25)
	button("m_deal","AD  $%d"%a.price if a!=null else "NO AD",x+bw+11,608,bw-4,66,GOLD if a!=null else SLATE,26)
	if car:button("m_preview","TEST LAP",x+2*bw+19,608,bw-4,66,TEAL,26)

func watchlist():
	bg()
	header("WATCH LIST","TOUCHLIST    /    NIGHT %d"%p.market.night,true)
	var pages=maxi(1,ceili(p.watch.size()/5.0))
	var start=d.watch_page*5
	if p.watch.is_empty():
		label("KEEP AN EYE ON A DEAL",center,312,55,GOLD,Big,1)
		label("Open any car or part ad and tap WATCH THIS MODEL.",center,387,29,PAPER,Head,1)
		label("New listings and price drops show up after race night.",center,430,24,FADE,Head,1)
	for i in range(start,mini(start+5,p.watch.size())):
		var key=p.watch[i]
		var a=mk.watch_deal(key)
		var model={"kind":key.get_slice(".",0),"id":key.get_slice(".",1)}
		var y=125+(i-start)*93
		box(m,y,u,85,DARK)
		picture(model,m+5,y+5,75)
		label(mk.item_name(model),m+98,y+25,30,PAPER,Big,0,u*0.34)
		label("WAITING FOR AN AD" if a==null else shop.tracks[int(a.town)].town+"   /   "+(mk.grade(a) if a.kind=="car" else "%d%% LEFT"%a.cond),m+98,y+58,21,FADE,Head,0,u*0.34)
		if a!=null:
			var text="WAS $%d"%a.was if a.price<a.was else "NEW TODAY" if a.age==0 else "%d RACES LEFT"%(a.life-a.age)
			label("$%d"%a.price,m+u*0.54,y+26,36,GOLD,Big,1)
			label(text,m+u*0.54,y+61,19,TEAL,Head,1)
			button("m_view:%d"%i,"OPEN AD",w-m-345,y+13,173,58,TEAL,27)
		button("m_forget:%d"%i,"REMOVE",w-m-150,y+13,132,58,SLATE,25)
	if pages>1:
		arrow("m_saves:-1",m+6,614,73,57,true)
		arrow("m_saves:1",m+236,614,73,57,false)
		label("PAGE %d / %d"%[d.watch_page+1,pages],m+157,642,26,GOLD,Big,1)
	label("Watching a model keeps it on your list. Sellers can still sell it.",w-m,642,22,FADE,Head,2,u-330)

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
	button("m_watch","WATCHING   /   REMOVE" if mk.watched(a) else "+ WATCH THIS MODEL",x+5,566,s-10,48,LILAC if mk.watched(a) else SLATE,25)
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
		label("NOW ON YOUR "+mk.nick(shop.active().name),mid,y+208,19,FADE,Head,0,mw)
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
			button("m_offer:%d"%i,"$%d"%mk.offer_price(a,i),rx+i*(sx+10),272,sx,82,SLATE,31,["POLITE","CHEEKY","LOWBALL"][i])
	if car:
		if a.seen:
			box(rx,382,rw,66,DARK)
			label("INSPECTED. NO SURPRISES LEFT",rx+rw/2,415,24,TEAL,Head,1,rw-20)
		else:button("m_inspect","KICK THE TIRES   $%d"%mk.INSPECT,rx,382,rw,66,TEAL,30)
		button("m_drive","FREE TEST LAP",rx,470,rw,60,SLATE,28)
		para("Test the stock car. Check for hidden problems before buying." if not p.owned.has(a.id) else "You own one. Buying this strips two parts for your shelf.",rx,556,rw,21,FADE,Head,23,3)
	else:
		var quote=mk.fit_quote(a)
		if not quote.is_empty():
			var swap=quote.old!=""
			var confirming=quote==d.fit_offer
			var title="TRADE & FIT" if swap else "BUY & FIT"
			if confirming:title="CONFIRM"
			button("m_fitdeal",title+"   $%d"%quote.cost,rx,389,rw,72,GOLD if confirming else TEAL,31)
			var details="Trade the fitted part for $%d credit. It leaves your car for good."%quote.credit if swap else "Mount this part on your current car right away."
			if mk.listed(quote.car):details="Pull your car ad before fitting a new part."
			para(details,rx,492,rw,23,PAPER,Head,26,3)
			para("Buy It sends a spare to your shelf instead.",rx,578,rw,20,FADE,Head,22,2)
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
	box(rx,190,rw,314,DARK)
	if a!=null:
		label(mk.item_name(a),rx+rw/2,216,31,GOLD,Big,1,rw-24)
		label("WORTH ABOUT $%d"%mk.value(a),rx+rw/2,245,20,FADE,Head,1,rw-20)
		for i in 3:
			var sx=(rw-40)/3.0
			button("m_step:%d"%i,"$%d"%mk.ask(a,i),rx+10+i*(sx+10),266,sx,78,GOLD if d.step==i else SLATE,28,["QUICK","FAIR","DREAMER"][i])
		label("Sells after a race %d%% of the time"%roundi(mk.ODDS[d.step]*100),rx+rw/2,366,20,PAPER,Head,1,rw-20)
		button("m_post","POST THE AD",rx+12,382,rw*0.56-14,53,TEAL,28)
		var confirm=d.scrap_uid==a.uid
		button("m_scrap",("CONFIRM " if confirm else "SCRAP ")+"$%d"%mk.scrap_price(a),rx+rw*0.56+6,382,rw*0.44-18,53,RED if confirm else SLATE,24)
		button("m_buyer","FIND A CASH BUYER",rx+12,450,rw-24,45,LILAC,24)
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
	button("m_call:%d"%shop.cast.find(c),"CHALLENGE "+c.short,w-m-sw+8,570,sw-16,59,LILAC,27)
	ticker(648)

# ---- mail --------------------------------------------------------------

func letter(m_):
	var c=shop.person(m_.who)
	if m_.kind=="duel":
		var t=shop.tracks[int(m_.track)]
		if m_.pink:return "PINK SLIPS at %s. Your %s against my %s. One on one, three laps."%[t.name,mk.nick(shop.active().name),mk.nick(shop.cars[shop.index_of(shop.rival(m_.who).car)].name)]
		return "%s  $%d says I beat you at %s. One on one, three laps."%[c.call,m_.stake,t.name]
	var mine=mk.find(mk.my_items(),m_.want)
	var theirs=mk.find(mk.their_items(m_.who),m_.give)
	if mine==null:return "That deal is off."
	var text="I'll give you "
	if theirs!=null:text+="my %s (%d%%)"%[mk.nick(mk.item_name(theirs)),theirs.cond]
	if m_.cash<0:text+=(" plus " if theirs!=null else "")+"$%d"%-int(m_.cash)
	text+=" for your %s."%mk.nick(mk.item_name(mine))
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
		button("m_accept:%d"%i,"CONFIRM" if duel and d.pending_mail==e.uid else "RACE" if duel else "DEAL",w-m-300,y+11,160,56,GOLD,30)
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
	button("m_open","TOUCHLIST",rx,628,rw*0.35-8,56,TEAL,27)
	button("m_weld","WELD SHOP",rx+rw*0.35+8,628,rw*0.37-16,56,LILAC,27)
	button("back_select","DONE",rx+rw*0.72+8,628,rw*0.28-8,56,GOLD,30)

# ---- drivers -----------------------------------------------------------

func roster():
	bg()
	header("PICK YOUR DRIVER","TWO FROM EVERY TOWN ON THE TOUR")
	var s=minf(112.0,(u*0.5-40)/5.0)
	var start=int(d.face/10)*10
	for i in range(start,mini(start+10,shop.cast.size())):
		var c=shop.cast[i]
		var x=m+4+int((i-start)/2)*(s+10)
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
	var y=para(who.bio,rx,362,rw,25,PAPER,Head,30,6)
	para('"%s"'%who.quote,rx,minf(y+12,548),rw,32,GOLD,Pen,30,2)
	var stock=shop.cars[shop.index_of(who.car)]
	box(m,474,5*(s+10)-6,104,DARK)
	image_rect(stock.portrait,m+6,480,92,92)
	label("USUALLY DRIVES",m+114,496,18,FADE)
	label(stock.name,m+114,524,31,PAPER,Big,0,5*(s+10)-130)
	label("What you'll see when you race them",m+114,554,20,FADE,Head,0,5*(s+10)-130)
	var span=5*(s+10)-6
	arrow("m_towns:-1",m+5,605,76,68,true)
	arrow("m_towns:1",m+span-81,605,76,68,false)
	label("TOWNS  %02d - %02d   /   %d"%[start/2+1,mini(shop.tracks.size(),start/2+5),shop.tracks.size()],m+span/2,628,30,GOLD,Big,1,span-190)
	label("Change drivers between tours",m+span/2,658,20,FADE,Head,1,span-188)
	button("m_hero","RACE AS "+who.short,w-m-u*0.36,598,u*0.36,84,GOLD,44)

# ---- head to head ------------------------------------------------------

func rival_board():
	bg()
	var rivals=d.rivals()
	var pages=ceili(rivals.size()/10.0)
	header("PICK A RIVAL","HEAD TO HEAD   /   WINS - LOSSES")
	var sw=(u-56)/5
	var start=d.rival_page*10
	for i in range(start,mini(start+10,rivals.size())):
		var who=rivals[i]
		var r=shop.rival(who.id)
		var x=m+(i%5)*(sw+14)
		var y=131+int((i-start)/5)*222
		var hi=d.who==who.id
		box(x,y,sw,210,GOLD if hi else DARK)
		mug(who,x+sw/2-59,y+8,118,INK if hi else Color(who.paint))
		label(who.short+"   %d-%d"%mk.record(who.id),x+sw/2,y+149,29,INK if hi else PAPER,Big,1,sw-12)
		label(shop.cars[shop.index_of(r.car)].name,x+sw/2,y+176,19,INK if hi else FADE,Head,1,sw-10)
		label("$%d"%r.cash+("    /    PINK SLIPS" if not p.owned.has(r.car) else ""),x+sw/2,y+197,18,INK if hi else TEAL,Head,1,sw-8)
		zone("m_opponent:%d"%i,x,y,sw,210)
	arrow("m_pages:-1",center-233,599,106,68,true)
	arrow("m_pages:1",center+127,599,106,68,false)
	label("PAGE  %d / %d"%[d.rival_page+1,pages],center,633,36,GOLD,Big,1)

func wager_item(a,x,y,sw,tag,key):
	box(x,y,sw,133,AD)
	label(tag,x+14,y+21,22,RUST,Big,0,sw-26)
	if a!=null:
		picture(a,x+10,y+39,83)
		label(mk.item_name(a),x+105,y+57,25,INK,Big,0,sw-113)
		var value=mk.rival_car_value(d.who) if a.kind=="car" and a.has("power") else mk.value(a)
		label("$%d"%value+("    /    %d%%"%a.cond if a.kind=="part" else ""),x+105,y+88,23,RUST,Head,0,sw-110)
	else:label("NO SPARES ON SHELF",x+sw/2,y+79,27,INK,Big,1,sw-18)
	if key!="":
		arrow("m_"+key+":-1",x+4,y+141,sw/2-11,44,true)
		arrow("m_"+key+":1",x+sw/2+7,y+141,sw/2-11,44,false)

func challenge():
	var c=shop.person(d.who)
	if c.is_empty():return
	var r=shop.rival(c.id)
	var t=shop.tracks[d.circuit]
	var lw=u*0.335
	var x=m+lw+28
	var sw=w-m-x
	var mid=x+sw/2
	box(m,193,lw,487,DARK)
	mug(c,m+14,207,126,Color(c.paint))
	var rx=m+158
	label(c.short,rx,226,41,GOLD,Big,0,lw-169)
	label("%d W   /   %d L"%mk.record(c.id),rx,267,23,PAPER,Head,0,lw-169)
	label("CARRIES  $%d"%r.cash,rx,294,22,TEAL,Head,0,lw-169)
	label("LIKES "+mk.copy.slot_names[shop.SLOTS.find(c.taste)],rx,319,19,FADE,Head,0,lw-169)
	arrow("m_who:-1",m+12,351,57,51,true)
	button("m_drivers","ALL RIVALS",m+84,351,lw-168,51,LILAC,27)
	arrow("m_who:1",m+lw-69,351,57,51,false)
	label("DECLINED" if d.mood<0 else "ACCEPTED" if d.mood>0 else "FROM "+c.short,m+15,435,26,RED if d.mood<0 else TEAL,Big,0,lw-30)
	box(m+12,459,lw-24,120,AD)
	para(d.say,m+23,481,lw-46,25,INK,Pen,26,4)
	label(shop.active().name+"  vs  "+shop.cars[shop.index_of(r.car)].name,m+lw/2,600,21,GOLD,Head,1,lw-22)
	button("m_pack","5 CARS    /    SIDE BET" if d.side_bet else "1 ON 1    /    GRUDGE MATCH",m+18,621,lw-36,45,SLATE,24)
	image_rect(t.panorama,x,193,sw,79)
	slab(mid-sw*0.31,213,sw*0.62,55,Color("091821ed"),4)
	label(t.name,mid,230,28,WHITE,Big,1,sw*0.61)
	label(t.town+"  /  "+("HOME TURF" if t.id==c.town else t.state),mid,255,17,TEAL,Head,1,sw*0.59)
	arrow("m_course:-1",x+8,202,55,60,true)
	arrow("m_course:1",x+sw-63,202,55,60,false)
	for i in 3:
		var slot=(sw-30)/3.0
		button("m_bet:%d"%i,["CASH","PARTS","PINK SLIPS"][i],x+i*(slot+15),288,slot,50,GOLD if i==d.stake_kind else SLATE,28)
	var deal=d.bet()
	if d.stake_kind==0:
		label("$%d EACH"%d.stake if d.stake>0 else "BRAGGING RIGHTS",mid,398,61,GOLD,Big,1,sw)
		label("Winner pockets $%d plus the race purse."%d.stake if d.stake>0 else "No bet. Just settle it on the dirt.",mid,446,24,PAPER,Head,1,sw-12)
		for i in 4:
			var bw=(sw-45)/4.0
			button("m_amount:%d"%[-100,-25,25,100][i],["-100","-25","+25","+100"][i],x+i*(bw+15),475,bw,63,SLATE,32)
	else:
		var pink=d.stake_kind==2
		var a={"kind":"car","id":deal.car} if pink else mk.find(mk.my_items(),deal.want)
		var b={"kind":"car","id":deal.prize,"power":r.power} if pink else mk.find(mk.their_items(c.id),deal.give)
		wager_item(a,x,355,sw/2-9,"YOU RISK","" if pink else "mybet")
		wager_item(b,mid+9,355,sw/2-9,"YOU CAN WIN","" if pink else "askbet")
		if pink:
			arrow("m_ride:-1",x+5,496,66,47,true)
			arrow("m_ride:1",x+sw-71,496,66,47,false)
			label("Switch your ride. Fitted parts and steel stay on the car.",mid,521,22,PAPER,Head,1,sw-164)
	var reason=mk.duel_reason(deal)
	var ready=not d.offer.is_empty() and d.offer==deal
	var rules="BEAT "+c.short+" IN A 5-CAR RACE" if d.side_bet else "3 LAPS   /   ONE ON ONE"
	label(reason if reason!="" else rules+"   /   QUITTING FORFEITS YOUR STAKE",mid,573,22,RED if reason!="" else FADE,Head,1,sw)
	button("m_send","PICK YOUR DRIVER" if p.hero=="" else "RACE FOR "+["CASH","PARTS","PINK SLIPS"][d.stake_kind] if ready and (d.stake_kind or d.stake) else "RACE FOR GLORY" if ready else "SEND CHALLENGE",x+5,600,sw-10,75,SLATE if reason!="" else GOLD if ready else TEAL,38)

# ---- salvage steel -----------------------------------------------------

func steel_art(index,x,y,s):
	draw_texture_rect_region(WeldArt,Rect2(x,y,s,s),Rect2((index%2)*320+2,(index/2)*320+2,316,316))

func weld_shop():
	bg()
	var car=shop.active()
	var current=shop.plates(car.id)
	var old=Armor.kit(current)
	var preview=Armor.fresh(d.steel)
	var kit=Armor.kit(preview)
	header("WELD SHOP",car.name+"    /    #"+car.number,true)
	var lw=u*0.325
	var x=m+lw+32
	var sw=w-m-x
	var mid=m+lw/2
	box(m,132,lw,550,DARK)
	box(m,132,lw,4,TEAL)
	steel_art(3,m+10,140,73)
	label("ON THE CAR",m+91,157,20,TEAL)
	label(old.name,m+91,190,34,PAPER,Big,0,lw-100)
	for side in [-1,1]:
		for i in 21:slab(mid+side*54-12,228+i*11,24,6,Color("02101995"),side*2)
	var z=minf(235.0/car.race_size.y,(lw-70)/car.race_size.x)
	draw_body(car,Vector2(mid,341),z)
	draw_plates(car,Vector2(mid,341),z,preview if d.steel!=current.kind else current)
	label("PREVIEW   /   "+kit.name if d.steel!=current.kind else "FITTED   /   "+old.name,mid,480,22,GOLD,Big,1,lw-16)
	label("NO STEEL" if not current.kind else "REPLACE PLATES" if current.hp<=0 else "STEEL   %d%%"%current.hp,m+15,520,24,cond_color(current.hp),Big,0,lw*0.55)
	label("BLOCK  %d%%"%roundi(Armor.block(current)*100),m+lw-14,519,22,TEAL,Head,2)
	meter(m+15,540,lw-30,current.hp/100.0,cond_color(current.hp))
	var can_fix=Armor.patchable(current)
	var reason="NO PATCH NEEDED" if current.hp>0 or not current.kind else "STEEL IS SHOT"
	if current.patches>=Armor.PATCHES:reason="NO PATCHES LEFT"
	button("m_patch","PATCH  $%d"%shop.patch_price() if can_fix else reason,m+20,565,lw-40,58,TEAL if can_fix and p.cash>=shop.patch_price() else SLATE,29)
	label("Next patch restores %d%%"%(Armor.ceiling(current)-15) if can_fix else "Patches used   %d / 2"%current.patches if current.kind else "Pick a set of plates to preview",mid,653,21,FADE,Head,1,lw-15)
	for i in 3:
		var k=Armor.KITS[i+1]
		var width=(sw-24)/3.0
		var xx=x+i*(width+12)
		var hot=d.steel==i+1
		box(xx,132,width,239,GOLD if hot else SLATE)
		box(xx+4,136,width-8,231,Color("263d46") if hot else DARK)
		var s=minf(width-8,149.0)
		steel_art(i,xx+(width-s)/2,141,s)
		label(k.name,xx+width/2,306,29,GOLD if hot else PAPER,Big,1,width-16)
		label("$%d   /   %d%% BLOCK"%[shop.steel_price(i+1),roundi(k.block*100)],xx+width/2,342,21,TEAL,Head,1,width-14)
		zone("m_kit:%d"%(i+1),xx,132,width,239)
	box(x,389,sw,58,AD)
	label(kit.quip,x+sw/2,418,30,INK,Pen,1,sw-28)
	for i in 3:
		var pos=x+(i+0.5)*sw/3
		label(["ADDED WEIGHT","TOP SPEED","STALL TIME"][i],pos,479,20,FADE,Head,1)
		var stall=g.Heat.STUN_TIME*(1.0-kit.block)*shop.perk("recover",1.0)
		label(["+%d LB"%kit.weight,"-%.1f MPH"%(kit.drag*0.37),"%.2f SEC"%stall][i],pos,517,40,TEAL if i==2 else GOLD,Big,1)
	label("Fresh steel softens hits. Worn plates keep their weight. Two patches, then replace.",x+sw/2,571,22,PAPER,Head,1,sw)
	var fitted=d.steel==current.kind
	var title="CUT OFF STEEL" if d.steel==0 else ("REPLACE" if fitted else "WELD ON")+"   $%d"%shop.steel_price(d.steel)
	if fitted and (not d.steel or current.hp==100):title="ALREADY FITTED"
	button("m_kit:0","BARE METAL",x+5,607,sw*0.32-16,67,PAPER if d.steel==0 else SLATE,29)
	button("m_torch",title,x+sw*0.32+9,607,sw*0.68-16,67,SLATE if shop.steel_price(d.steel)>p.cash or title=="ALREADY FITTED" else GOLD,36)
