extends RefCounted
# Taps on the Touchlist, trade table, workbench and driver screens.

const TABS = ["cars","parts","sell","trade","mail"]
var g
var market
var shop
var trail = []
var tab = "cars"
var ad = null
var say = ""
var mood = 0
var pick = 0
var step = 1
var page = 0
var slot = 0
var bench_page = 0
var face = 0
var after = ""
var who = ""
var mine = -1
var theirs = 0
var cash = 0

func _init(game,race_seed=0):
	g = game
	shop = game.garage
	market = preload("res://game/market.gd").new(shop,race_seed)
	shop.save()

func open(state):
	trail.append(g.state)
	g.set_state(state)

func back():
	var to = trail.pop_back() if not trail.is_empty() else "home"
	if to=="touchlist" and market.p.hero=="":to="home"
	g.set_state(to)

func open_cast(then=""):
	after = then
	face = 0
	for i in shop.cast.size():
		if shop.cast[i].id==g.profile.hero:face=i
	open("cast")

func rivals():
	return shop.cast.filter(func(c):return c.id!=g.profile.hero)

func items():
	var out = market.my_items().filter(func(a):return market.can_sell(a))
	return out

func item(list,i):
	return list[i] if i>=0 and i<list.size() else null

func my_side():
	return item(market.my_items(),mine)

func their_side():
	return item(market.their_items(who),theirs)

func greet(id):
	who = id
	mine = -1
	theirs = 0
	cash = 0
	mood = 0
	say = shop.person(id).quote

func set_tab(name):
	tab = name
	pick = 0
	page = 0
	say = ""
	if tab=="trade" and (who=="" or who==g.profile.hero):greet(rivals()[0].id)

func bench_list():
	return g.profile.shelf.filter(func(a):return shop.parts[a.id].slot==shop.SLOTS[slot])

func note(text,good=true,time=1.6):
	if good:
		g.sound.play("buy",-7.0)
		g.buzz(20)
	else:g.sound.play("thump",-10.0)
	g.show_message(text,time)

func act(key):
	if not key.begins_with("m_"):return false
	var word = key.substr(2)
	var n = int(word.get_slice(":",1)) if word.contains(":") else 0
	word = word.get_slice(":",0)
	match word:
		"open":
			set_tab(tab if g.state!="touchlist" else "cars")
			open("touchlist")
		"mail":
			set_tab("mail")
			open("touchlist")
		"tab":set_tab(TABS[n])
		"bench":
			bench_page=0
			open("workbench")
		"cast":open_cast()
		_:
			if g.state=="cast":cast_act(word,n)
			elif g.state=="workbench":bench_act(word,n)
			elif g.state=="listing":listing_act(word,n)
			elif g.state=="touchlist":list_act(word,n)
	return true

func cast_act(word,n):
	if word=="face":
		face=n
	elif word=="hero":
		var c = shop.cast[face]
		if not g.profile.cup.is_empty() and g.profile.hero!="" and g.profile.hero!=c.id:
			note("FINISH YOUR TOUR BEFORE CHANGING DRIVERS",false,2.2)
			return
		g.profile.hero=c.id
		if not g.profile.cup.is_empty():
			# A tour started before drivers had names. Swap the double out of the field.
			var field = g.profile.cup.field
			for i in field.size():
				if field[i]==c.id:
					for x in shop.cast:
						if x.id!=c.id and not field.has(x.id):
							field[i]=x.id
							for table in ["points","wins"]:
								if g.profile.cup[table].has(c.id):
									g.profile.cup[table][x.id]=g.profile.cup[table][c.id]
									g.profile.cup[table].erase(c.id)
							break
		g.profile.mail=g.profile.mail.filter(func(m):return m.who!=c.id)
		if who==c.id:who=""
		shop.save()
		if after=="events":g.set_state("events")
		else:back()
		note("%s IS BEHIND THE WHEEL"%c.short)

func bench_act(word,n):
	match word:
		"slot":
			slot=n
			bench_page=0
		"fit":
			var a = item(bench_list(),n)
			if a!=null and shop.install(a.uid):note("BOLTED ON!")
		"strip":
			if shop.uninstall(shop.SLOTS[slot]):note("BACK ON THE SHELF")
			else:note("NOTHING TO REMOVE" if not shop.ride(shop.base().id).parts.has(shop.SLOTS[slot]) else "YOUR SHELF IS FULL",false)
		"fix":
			var list = shop.ride(shop.base().id).faults
			if n<list.size():
				var f = list[n]
				if shop.repair(f):note("FIXED: %s"%shop.faults[f].name)
				else:note("EARN CASH IN ANY RACE",false)
		"more":bench_page+=1

func listing_act(word,n):
	if ad==null:return
	match word:
		"inspect":
			var before = ad.hidden.size()
			if market.inspect(ad):
				say="Okay, okay. I was getting to that." if before else "Told you. Honest as the day is long."
				note("FOUND %d MORE PROBLEM%s"%[before,"" if before==1 else "S"] if before else "CLEAN. NOTHING HIDDEN")
			else:note("NEED $%d"%market.INSPECT,false)
		"offer":
			var out = market.haggle(ad,n)
			say=out[1]
			if out[0]:note("PRICE DROPPED TO $%d"%ad.price)
			elif not out[2]:
				back()
				note("THE SELLER GHOSTED YOU",false,2.2)
			else:note("NO DEAL",false,0.9)
		"buy":
			var why = market.reason(ad)
			if why!="":
				note(why,false)
				return
			var text = market.buy(ad)
			ad=null
			back()
			note(text,true,2.4)

func list_act(word,n):
	match word:
		"ad":
			var list = market.ads("car" if tab=="cars" else "part")
			if n<list.size():
				ad=list[n]
				say=market.line(ad)
				open("listing")
		"pick":pick=n
		"more":
			page+=1
			pick=-1
		"step":step=n
		"post":
			var a = item(items(),pick)
			if a==null:return
			if market.post(a,step):
				note("AD POSTED. CHECK BACK AFTER A RACE",true,2.0)
				pick=0
			else:note("%d ADS IS THE LIMIT"%market.AD_LIMIT,false)
		"scrap":
			var a = item(items(),pick)
			if a==null:return
			var got = market.scrap(a)
			if got:note("SCRAPPED FOR $%d"%got)
			pick=0
		"pull":
			if n<g.profile.market.mine.size():
				if market.pull(g.profile.market.mine[n].uid):note("AD TAKEN DOWN",true,1.0)
				else:note("YOUR SHELF IS FULL",false)
		"who":
			var list = rivals()
			var i = 0
			for j in list.size():
				if list[j].id==who:i=j
			greet(list[posmod(i+n,list.size())].id)
		"mine":
			mine=posmod(mine+1+n,market.my_items().size()+1)-1
			mood=0
		"theirs":
			theirs=posmod(theirs+1+n,market.their_items(who).size()+1)-1
			mood=0
		"cash":
			cash=clampi(cash+n,-3000,maxi(0,g.profile.cash))
			mood=0
		"even":
			# Ask them to name a number both sides can live with.
			cash=0
			var a = my_side()
			var b = their_side()
			if a==null and b==null:return
			var low = -int(shop.rival(who).cash)
			for c in range(snappedi(low,5),4000,5):
				if market.feeling(who,a,b,c)>=1.0:
					cash=c
					break
			say="Call it even at that and we'll shake."
			mood=1
		"shake":
			var stop = market.blocked(who,my_side(),their_side(),cash)
			if stop!="":
				note(stop,false,2.0)
				return
			var c = shop.person(who)
			var result = market.propose(who,my_side(),their_side(),cash)
			mood=2 if result==1 else -1 if result==0 else -2
			say=c.yes if result==1 else c.no if result==0 else c.insult
			if result==1:
				note("DEAL!")
				mine=-1
				theirs=0
				cash=0
			else:note("NO DEAL" if result==0 else "YOU INSULTED %s"%c.short,false)
		"toss":
			if n<g.profile.mail.size():
				g.profile.mail.remove_at(n)
				shop.save()
		"accept":
			if n>=g.profile.mail.size():return
			var m = g.profile.mail[n]
			if m.kind=="duel":
				var why = market.duel_reason(m)
				if why!="":note(why,false,2.0)
				else:g.start_duel(m)
			else:
				var why = market.accept(m)
				if why=="":note("DEAL!  %s"%shop.person(m.who).short)
				else:note(why,false,2.0)
