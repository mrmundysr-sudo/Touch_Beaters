extends RefCounted
# Taps on the Touchlist, trade table, workbench and driver screens.

const TABS = ["cars","parts","sell","trade","mail","challenge"]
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
var steel = 1
var stake_kind = 0
var stake = 50
var circuit = 0
var offer = {}
var side_bet=false
var pending_mail = ""
var rival_page = 0
var watch_page = 0
var pick_part = 0
var ask_part = 0
var catalog_slot=-1
var focus=0
var fit_offer={}
var scrap_uid=""

func _init(game,race_seed=0):
	g = game
	shop = game.garage
	market = preload("res://game/market.gd").new(shop,race_seed)
	shop.save()

func open(state):
	trail.append(g.state)
	g.set_state(state)

func back():
	fit_offer.clear()
	scrap_uid=""
	var to = trail.pop_back() if not trail.is_empty() else "home"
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
	scrap_uid=""
	pick = 0
	page = 0
	say = ""
	if tab in ["trade","challenge"]:
		if who=="" or who==g.profile.hero:greet(rivals()[0].id)
		if tab=="challenge":
			prepare(who)
			side_bet=false
	pending_mail=""

func bench_list():
	return g.profile.shelf.filter(func(a):return shop.parts[a.id].slot==shop.SLOTS[slot])

func note(text,good=true,time=1.6):
	if good:
		g.sound.play("buy",-7.0)
		g.buzz(20)
	else:g.sound.play("thump",-10.0)
	g.show_message(text,time)

# New arrivals first. The ordering of chassis in saved garages stays intact.
func catalog():
	var items_=[]
	if catalog_slot<0:
		for c in shop.cars.slice(15)+shop.cars.slice(0,15):
			items_.append({"kind":"car","id":c.id})
	else:
		for a in shop.parts.values():
			if a.slot==shop.SLOTS[catalog_slot]:
				items_.push_front({"kind":"part","id":a.id,"cond":100})
	return items_

func catalog_act(word,n):
	var list=catalog()
	var current=list[focus]
	match word:
		"section":
			catalog_slot=n
			focus=0
		"focus":focus=n
		"sheet":focus=12*posmod(int(focus/12)+n,ceili(list.size()/12.0))
		"pin":
			market.watch(current)
			note("WATCHING "+market.item_name(current) if market.watched(current) else "REMOVED FROM WATCH LIST")
		"preview":
			if current.kind=="car":g.test_drive(shop.index_of(current.id))
		"deal":
			var found=market.watch_deal(market.watch_key(current))
			if found==null:
				note("NO AD TONIGHT. WATCH FOR THE NEXT ONE",false)
				return
			ad=found
			say=market.line(ad)
			open("listing")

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
		"call":
			var on_grid=g.state=="events"
			if g.state!="touchlist":
				open("touchlist")
			set_tab("challenge")
			prepare(shop.cast[n].id)
			if on_grid:
				circuit=shop.tracks.find(g.track())
				side_bet=g.mode==g.Quick
		"catalog":
			catalog_slot=0 if tab=="parts" else -1
			focus=0
			open("catalog")
		"watchlist":
			watch_page=0
			open("watchlist")
		"saves":
			watch_page=posmod(watch_page+n,maxi(1,ceili(g.profile.watch.size()/5.0)))
		"forget":
			if n>=g.profile.watch.size():return
			g.profile.watch.remove_at(n)
			watch_page=mini(watch_page,maxi(0,ceili(g.profile.watch.size()/5.0)-1))
			shop.save()
		"view":
			if n>=g.profile.watch.size():return
			ad=market.watch_deal(g.profile.watch[n])
			if ad!=null:
				say=market.line(ad)
				open("listing")
			else:note("NO LISTING TONIGHT. TRY AFTER A RACE",false)
		"weld":
			steel=maxi(1,int(shop.plates(shop.base().id).kind))
			open("weld")
		"kit":steel=n
		"patch","torch":
			var kind=int(shop.plates(shop.base().id).kind) if word=="patch" else steel
			if shop.weld(kind,word=="patch"):
				steel=kind
				g.sound.play("hit",-9.0,1.35)
				note("GOOD FOR ANOTHER ROUND" if word=="patch" else "THAT'LL HOLD!" if kind else "BACK TO BARE METAL")
			else:note("CHECK YOUR CASH AND THE PLATE CONDITION",false)
		"bench":
			bench_page=0
			open("workbench")
		"cast":open_cast()
		_:
			if g.state=="catalog":catalog_act(word,n)
			elif g.state=="cast":cast_act(word,n)
			elif g.state=="workbench":bench_act(word,n)
			elif g.state=="listing":listing_act(word,n)
			elif g.state=="rivals" or (g.state=="touchlist" and tab=="challenge"):challenge_act(word,n)
			elif g.state=="touchlist":list_act(word,n)
	return true

func cast_act(word,n):
	if word=="face":
		face=n
	elif word=="towns":
		face=posmod(int(face/10)+n,ceili(shop.cast.size()/10.0))*10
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
		else:
			back()
			if after=="challenge":set_tab("challenge")
		after=""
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
				else:note("EARN CASH IN A HEAT",false)
		"more":bench_page+=1

func listing_act(word,n):
	if ad==null:return
	if word!="fitdeal":fit_offer.clear()
	match word:
		"watch":
			market.watch(ad)
			watch_page=mini(watch_page,maxi(0,ceili(g.profile.watch.size()/5.0)-1))
			note("WATCHING THIS MODEL FOR NEW DEALS" if market.watched(ad) else "REMOVED FROM WATCH LIST")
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
		"drive":g.test_drive(shop.index_of(ad.id))
		"fitdeal":
			if market.listed(shop.base().id):
				note("PULL YOUR CAR AD FIRST",false)
				return
			var quote=market.fit_quote(ad)
			if quote.is_empty():return
			if g.profile.cash<quote.cost:
				note("NEED $%d MORE"%(quote.cost-g.profile.cash),false)
				return
			if fit_offer!=quote:
				fit_offer=quote
				return
			if market.buy_fitted(ad,fit_offer):
				var name=market.item_name(ad)
				ad=null
				back()
				note(name+" FITTED")
			else:note("DEAL CHANGED. CHECK YOUR CASH",false)
			fit_offer.clear()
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
	if word!="scrap":scrap_uid=""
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
		"buyer":
			var a=item(items(),pick)
			if a==null:return
			var bid=market.best_buyer(a)
			if bid.who=="":
				note("NO CASH OFFERS TONIGHT",false)
				return
			set_tab("trade")
			greet(bid.who)
			mine=market.my_items().find_custom(func(x):return x.uid==a.uid)
			theirs=-1
			cash=-bid.price
			say="Cash in hand. You shake, I pay."
		"scrap":
			var a = item(items(),pick)
			if a==null:return
			if scrap_uid!=a.uid:
				scrap_uid=a.uid
				return
			scrap_uid=""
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
				elif pending_mail!=m.uid:
					pending_mail=m.uid
					note("LEAVING THE HEAT FORFEITS YOUR "+("CAR" if m.pink else "BET")+". TAP AGAIN TO RACE",false,3.0)
				else:g.start_duel(m)
			else:
				var why = market.accept(m)
				if why=="":note("DEAL!  %s"%shop.person(m.who).short)
				else:note(why,false,2.0)

# Outgoing grudge matches. An accepted offer is a preview until the second tap.
func prepare(id):
	greet(id)
	offer={}
	stake_kind=0
	stake=mini(50,int(g.profile.cash))
	circuit=shop.tracks.find_custom(func(t):return t.id==shop.person(id).town)
	pick_part=0
	ask_part=0
	market.their_items(id)
	say=shop.person(id).call

func bet():
	var m=market.challenge(who,circuit,stake_kind,stake,item(g.profile.shelf,pick_part),item(shop.rival(who).shelf,ask_part))
	m.pack=side_bet
	return m

func challenge_act(word,n):
	var list=rivals()
	var r=shop.rival(who)
	match word:
		"drivers":
			rival_page=int(list.find(shop.person(who))/10)
			open("rivals")
			return
		"pages":
			rival_page=posmod(rival_page+n,ceili(list.size()/10.0))
			return
		"opponent":
			prepare(list[n].id)
			back()
			return
		"who":
			prepare(list[posmod(list.find(shop.person(who))+n,list.size())].id)
			return
		"ride":
			if g.mode==g.Cup and not g.profile.cup.is_empty():
				note("PICK A CAR OUTSIDE THE CIRCUIT",false)
				return
			var cars=shop.owned_cars()
			shop.select_car(cars[posmod(cars.find(g.profile.driver)+n,cars.size())])
			shop.save()
		"pack":side_bet=not side_bet
		"course":circuit=posmod(circuit+n,shop.tracks.size())
		"bet":stake_kind=n
		"amount":stake=clampi(stake+n,0,int(g.profile.cash))
		"mybet":pick_part=posmod(pick_part+n,maxi(1,g.profile.shelf.size()))
		"askbet":ask_part=posmod(ask_part+n,maxi(1,r.shelf.size()))
		"send":
			if g.profile.hero=="":
				open_cast("challenge")
				return
			var m=bet()
			var why=market.duel_reason(m)
			if why!="":
				note(why,false)
				return
			if not offer.is_empty() and offer==m:
				g.start_duel(m)
				return
			var no=market.refusal(m)
			mood=1 if no=="" else -1
			offer=m if mood==1 else {}
			say=shop.person(who).yes if mood==1 else shop.person(who).no+" "+no
			g.sound.play("buy" if mood==1 else "thump",-7.0)
			return
		_:return
	offer={}
	mood=0
	say=shop.person(who).call
