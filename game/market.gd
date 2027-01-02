extends RefCounted
# TOUCHLIST. A small offline economy: classified ads, haggling, rivals who
# shop the same ads, trades and grudge matches. The clock is races finished.
# Nothing here touches the network.

const Armor = preload("res://game/armor.gd")
const LOCAL_PARTS={"azalea":"e9","copper":"n7","peanut":"g7","granite":"t7","mesa":"s8","pier":"t6","oak":"g6","coaster":"s6","star":"b6","grade":"e7","bluff":"n6","steam":"s7","bayou":"e8"}
const CAR_ADS = 6
const PART_ADS = 12
const AD_LIMIT = 6
const MAIL_LIMIT = 5
const OFFERS = [0.90,0.78,0.62]
const ASKING = [0.55,0.80,1.05]
const ODDS = [0.86,0.48,0.14]
const INSPECT = 15
var shop
var p
var copy
var rng = RandomNumberGenerator.new()

func _init(garage,race_seed=0):
	shop = garage
	p = garage.profile
	copy = JSON.parse_string(FileAccess.get_file_as_string("res://data/market.json"))
	if race_seed:rng.seed=race_seed
	else:rng.randomize()
	if not p.market.has("ads"):p.market={"ads":[],"mine":[],"night":0}
	p.market.ads = p.market.ads.filter(func(a):return shop.index_of(a.id)>=0 if a.kind=="car" else shop.parts.has(a.id))
	p.market.mine = p.market.mine.filter(func(a):return shop.index_of(a.id)>=0 if a.kind=="car" else shop.parts.has(a.id))
	stock()

func any(list):
	return list[rng.randi()%list.size()]

func ads(kind):
	return p.market.ads.filter(func(a):return a.kind==kind)

func ad(uid):
	for a in p.market.ads:
		if a.uid==uid:return a
	return null

func watch_key(a):
	return a.kind+"."+a.id

func watch(a):
	var k=watch_key(a)
	if k in p.watch:p.watch.erase(k)
	else:p.watch.append(k)
	shop.save()

func watched(a):
	return watch_key(a) in p.watch

func watch_deal(key):
	var best=null
	for a in p.market.ads:
		if watch_key(a)==key and (best==null or a.price<best.price):best=a
	return best

func stock(at=-1):
	# A local specialty is guaranteed on return from that stop.
	if at>=0 and LOCAL_PARTS.has(shop.tracks[at].id):
		var local=LOCAL_PARTS[shop.tracks[at].id]
		var parts=ads("part")
		var already=parts.find_custom(func(a):return a.id==local)
		if already>=0:
			parts[already].town=at
		else:
			if parts.size()>=PART_ADS:
				parts.sort_custom(func(a,b):return a.age>b.age)
				p.market.ads.erase(parts.front())
			p.market.ads.push_front(part_ad(local,at))
	# One wanted ad can surface each night. Fill a vacant spot only, so
	# another seller never loses a live ad and the local special survives.
	if at>=0:
		var wanted=p.watch.filter(func(k):return watch_deal(k)==null)
		var first=rng.randi_range(0,maxi(0,wanted.size()-1))
		for j in wanted.size():
			var key=wanted[(first+j)%wanted.size()]
			var id=key.get_slice(".",1)
			if key.begins_with("car.") and shop.index_of(id)>=0 and ads("car").size()<CAR_ADS:
				p.market.ads.push_front(car_ad(id))
				break
			if key.begins_with("part.") and shop.parts.has(id) and ads("part").size()<PART_ADS:
				p.market.ads.push_front(part_ad(id))
				break
	while ads("car").size()<CAR_ADS:p.market.ads.append(car_ad())
	while ads("part").size()<PART_ADS:
		var a = part_ad()
		for i in 8:
			if ads("part").filter(func(b):return b.id==a.id).is_empty():break
			a=part_ad()
		p.market.ads.append(a)

func new_part(id="",low=28,high=97):
	if id=="":
		# Cheap iron is everywhere. The good stuff comes and goes.
		var pool = shop.parts.values()
		var a = any(pool)
		for i in 2:
			var b = any(pool)
			if b.price<a.price:a=b
			if rng.randf()<0.45:break
		id=a.id
	return {"uid":shop.serial(),"id":id,"cond":rng.randi_range(low,high)}

func pick_faults(n):
	var keys = shop.faults.keys()
	var out = []
	while out.size()<n:
		var f = any(keys)
		if not out.has(f):out.append(f)
	return out

func car_ad(id=""):
	if id=="":
		var pool = []
		var listed = ads("car").map(func(a):return a.id)
		for c in shop.cars:
			if listed.has(c.id):continue
			# Cars missing from the garage turn up far more often.
			for i in (1 if p.owned.has(c.id) else 5):pool.append(c.id)
		id = any(pool)
	var count = [0,1,1,2,2,3,3,4][rng.randi()%8]
	var wrong = pick_faults(count)
	var hidden = []
	for f in wrong.duplicate():
		if rng.randf()<0.27:
			hidden.append(f)
			wrong.erase(f)
	var fitted = {}
	if rng.randf()<0.30:
		var a = new_part("",45,95)
		fitted[shop.parts[a.id].slot]=a
	var worth = shop.car_value(id,{"faults":wrong,"parts":fitted},[0,0,0])
	var price = maxi(60,snappedi(int(worth*rng.randf_range(0.82,1.24)),5))
	return {"uid":shop.serial(),"kind":"car","id":id,"faults":wrong,"hidden":hidden,"parts":fitted,"price":price,"was":price,
		"seller":rng.randi()%copy.sellers.size(),"town":rng.randi()%shop.tracks.size(),"line":rng.randi()%copy.car_lines.size(),
		"flex":rng.randf_range(-0.10,0.09),"tries":0,"seen":false,"firm":false,"age":0,"life":rng.randi_range(2,6)}

func part_ad(id="",at=-1):
	var a = new_part(id)
	var price = maxi(20,snappedi(int(shop.part_value(a)*rng.randf_range(0.76,1.30)),5))
	return {"uid":a.uid,"kind":"part","id":a.id,"cond":a.cond,"price":price,"was":price,
		"seller":rng.randi()%copy.sellers.size(),"town":at if at>=0 else rng.randi()%shop.tracks.size(),"line":rng.randi()%copy.part_lines.size(),
		"flex":rng.randf_range(-0.10,0.09),"tries":0,"seen":true,"firm":false,"age":0,"life":rng.randi_range(2,5)}

func seller(a):
	return copy.sellers[int(a.seller)]

func line(a):
	var s = copy[a.kind+"_lines"][int(a.line)]
	return s%int(a.price) if s.contains("%d") else s

func grade(a):
	var n = a.faults.size()
	return ["RUNS GREAT","RUNS","RUNS, MOSTLY","ROLLS","YARD ART"][mini(4,n)]

# ---- buying ------------------------------------------------------------

func reason(a):
	if not is_same(ad(a.uid),a):return "THAT AD EXPIRED"
	if p.cash<a.price:return "NEED $%d MORE"%(int(a.price)-p.cash)
	if a.kind=="part" and p.shelf.size()>=shop.SHELF_LIMIT:return "YOUR SHELF IS FULL"
	if a.kind=="car" and p.owned.has(a.id) and p.shelf.size()+2>shop.SHELF_LIMIT:return "NEED SHELF SPACE"
	return ""

func inspect(a):
	if not is_same(ad(a.uid),a) or a.kind!="car" or a.seen or p.cash<INSPECT:return false
	p.cash-=INSPECT
	a.seen=true
	if not a.hidden.is_empty():
		# Catching a seller in a fib knocks the repair bill off the price.
		var cut = 0
		for f in a.hidden:
			a.faults.append(f)
			cut+=shop.fix_cost(a.id,f,false)
		a.hidden=[]
		a.price=maxi(40,snappedi(int(a.price-cut*0.8),5))
	shop.save()
	return true

# Returns [accepted, what the seller says, ad still up]
func offer_price(a,step):
	return maxi(15,snappedi(int(a.price*OFFERS[step]),5))

func haggle(a,step):
	if not is_same(ad(a.uid),a):return [false,copy.ghost,false]
	if a.firm:return [false,any(copy.firm),true]
	var offer = offer_price(a,step)
	var floor_at = seller(a)[1]+a.flex-shop.perk("haggle")-0.03*minf(4,a.age)
	a.tries+=1
	if OFFERS[step]>=floor_at:
		a.price=offer
		a.firm=true
		shop.save()
		return [true,any(copy.yes),true]
	if step==2 and rng.randf()<0.25:
		p.market.ads.erase(a)
		shop.save()
		return [false,copy.ghost,false]
	if a.tries>=2:
		a.firm=true
		shop.save()
		return [false,any(copy.firm),true]
	a.price=maxi(int(a.price*floor_at),snappedi(int(a.price*0.95),5))
	shop.save()
	return [false,any(copy.counter),true]

func buy(a):
	if a==null or reason(a)!="":return ""
	p.cash-=int(a.price)
	p.deals+=1
	p.market.ads.erase(a)
	var say = "BOLT IT ON AT THE WORKBENCH"
	if a.kind=="part":p.shelf.append({"uid":a.uid,"id":a.id,"cond":int(a.cond)})
	elif p.owned.has(a.id):
		for x in strip(a):p.shelf.append(x)
		say="STRIPPED FOR PARTS. CHECK YOUR SHELF"
	else:
		var surprise = a.hidden.size()
		shop.add_car(a.id,{"faults":a.faults+a.hidden,"parts":a.parts})
		say="SURPRISE! %d THING%s THEY DIDN'T MENTION"%[surprise,"" if surprise==1 else "S"] if surprise else "SHE'S YOURS. TITLE'S IN THE GLOVE BOX"
	shop.save()
	return say

# A second copy of a car you own is worth more in pieces.
func strip(a):
	var out = []
	for slot in a.parts:out.append(a.parts[slot])
	var budget = minf(shop.cars[shop.index_of(a.id)].price*0.45,a.price*0.65)
	var pool = shop.parts.values().filter(func(b):return b.price<=maxf(60.0,budget))
	while out.size()<2:out.append(new_part(any(pool).id,45,88))
	return out.slice(0,2)

# A direct fit is a separate purchase route. Confirm the exact ad, fitted
# part and net cash again at checkout. It uses no space on the shelf.
func fit_quote(a):
	if a==null or a.kind!="part" or not is_same(ad(a.uid),a):return {}
	var id=shop.base().id
	var slot=shop.parts[a.id].slot
	var old=shop.ride(id).parts.get(slot)
	var credit=0 if old==null else mini(int(a.price),snappedi(int(shop.part_value(old)*0.50),5))
	return {"ad":a.uid,"car":id,"slot":slot,"old":"" if old==null else old.uid,"credit":credit,"cost":int(a.price)-credit}

func buy_fitted(a,quote):
	if quote.is_empty() or quote!=fit_quote(a) or listed(quote.car) or p.cash<quote.cost:return false
	var fitted=shop.ride(quote.car).parts
	var previous=fitted.get(quote.slot)
	var index=p.market.ads.find(a)
	p.market.ads.remove_at(index)
	p.cash-=quote.cost
	p.deals+=1
	fitted[quote.slot]={"uid":a.uid,"id":a.id,"cond":int(a.cond)}
	shop.save()
	if shop.save_failed:
		if previous==null:fitted.erase(quote.slot)
		else:fitted[quote.slot]=previous
		p.cash+=quote.cost
		p.deals-=1
		p.market.ads.insert(index,a)
		return false
	return true

# ---- selling -----------------------------------------------------------

func listed(id):
	for a in p.market.mine:
		if a.kind=="car" and a.id==id:return true
	return false

func value(item):
	return shop.car_value(item.id) if item.kind=="car" else shop.part_value(item)

func ask(item,step):
	return maxi(10,snappedi(int(value(item)*ASKING[step]),5))

func scrap_price(item):
	return maxi(5,snappedi(int(value(item)*0.30),5))

func can_sell(item):
	if item.kind=="part":return true
	var out = p.market.mine.filter(func(a):return a.kind=="car").size()
	return shop.can_part_with(item.id) and not listed(item.id) and p.owned.size()-out>1

func post(item,step):
	if p.market.mine.size()>=AD_LIMIT or not can_sell(item):return false
	if item.kind=="part":
		var a = shop.shelf_part(item.uid)
		if a==null:return false
		p.market.mine.append({"uid":a.uid,"kind":"part","id":a.id,"cond":int(a.cond),"price":ask(item,step),"step":step,"age":0})
		p.shelf.erase(a)
	else:
		# A listed car stays in the garage until somebody turns up with cash.
		p.market.mine.append({"uid":shop.serial(),"kind":"car","id":item.id,"price":ask(item,step),"step":step,"age":0})
	shop.save()
	return true

func pull(uid):
	for a in p.market.mine:
		if a.uid==uid:
			if a.kind=="part":
				if p.shelf.size()>=shop.SHELF_LIMIT:return false
				p.shelf.append({"uid":a.uid,"id":a.id,"cond":int(a.cond)})
			p.market.mine.erase(a)
			shop.save()
			return true
	return false

func scrap(item):
	if not can_sell(item):return 0
	var got = scrap_price(item)
	if item.kind=="part":
		var a = shop.shelf_part(item.uid)
		if a==null:return 0
		p.shelf.erase(a)
	else:shop.remove_car(item.id)
	p.cash+=got
	p.flips+=1
	shop.save()
	return got

func delist(id):
	p.market.mine=p.market.mine.filter(func(a):return a.kind!="car" or a.id!=id)

# ---- the world between races -------------------------------------------

func news(text):
	p.news.push_front(text)
	p.news=p.news.slice(0,6)

# Rivals keep pace with the player's garage, never far beyond it.
func power_cap():
	var best = 0
	for id in p.owned:
		best=maxi(best,shop.rating(id)-shop.rating(id,{"faults":[],"parts":{}},[0,0,0]))
	return clampi(ceili(best/26.0)+1,1,8)

func tick(places=[],at=-1):
	var prices={}
	for a in p.market.ads:
		if watched(a):prices[a.uid]=a.price
	p.market.night=int(p.market.night)+1
	for i in places.size():
		if places[i]!="you":
			var r = shop.rival(places[i])
			r.cash=mini(2000,int(r.cash)+[90,65,45,35,25][i])
	sell_mine()
	rivals_shop()
	for a in p.market.ads.duplicate():
		a.age+=1
		# Stale ads drop their price, then vanish.
		if a.age>=a.life:p.market.ads.erase(a)
		elif a.age>=2 and not a.firm:a.price=maxi(20,snappedi(int(a.price*0.94),5))
	stock(at)
	for a in p.market.ads:
		if watched(a) and a.price<prices.get(a.uid,INF):
			news("WATCH   /   %s   $%d"%[item_name(a),a.price])
	for m in p.mail.duplicate():
		m.life-=1
		if m.life<=0 or not valid(m):p.mail.erase(m)
	if p.hero!="" and p.mail.size()<MAIL_LIMIT and rng.randf()<0.62:write_mail()
	shop.save()

func wear():
	# Aftermarket parts lose a little edge. They never fail.
	var r = shop.ride(shop.base().id)
	for slot in r.parts:
		r.parts[slot].cond=maxi(20,int(r.parts[slot].cond)-rng.randi_range(1,3))

func sell_mine():
	for a in p.market.mine.duplicate():
		a.age+=1
		if a.kind=="car" and (not shop.can_part_with(a.id)):
			if not p.owned.has(a.id):p.market.mine.erase(a)
			continue
		# A seller cannot list a fully built car, pull the motor, then
		# collect the price of the old build while keeping the motor.
		if a.kind=="car":
			a.price=mini(int(a.price),ask(a,int(a.step)))
		if rng.randf()<ODDS[int(a.step)]:
			p.market.mine.erase(a)
			p.cash+=int(a.price)
			p.flips+=1
			news("SOLD! YOUR %s   +$%d"%[nick(item_name(a)),a.price])
			if a.kind=="car":shop.remove_car(a.id)

func rivals_shop():
	for who in shop.cast:
		var r=shop.rival(who.id)
		# Occasional cash from a day job keeps the backmarkers in the market.
		if who.id==p.hero:continue
		if r.cash<200:r.cash+=15
		if r.power<1:continue
		var level=clampi(1+int(r.power)/3,1,3)
		var price=Armor.price(level,who.perk.get("weld",1.0))
		if r.cash>=price+100 and (not r.plate.kind or r.plate.hp==0) and rng.randf()<0.28:
			r.plate=Armor.fresh(level)
			r.cash-=price
	for who in shop.cast:
		if who.id==p.hero or rng.randf()>0.105:continue
		var r = shop.rival(who.id)
		var picks = ads("part").filter(func(a):return a.price<=r.cash-100 and a.price>=90)
		if picks.is_empty():continue
		var a = picks[0]
		for b in picks:
			if shop.parts[b.id].slot==who.taste:a=b
		p.market.ads.erase(a)
		r.cash=int(r.cash)-int(a.price)
		if r.shelf.size()<3 and rng.randf()<0.5:r.shelf.append({"uid":a.uid,"id":a.id,"cond":int(a.cond)})
		else:r.power=mini(power_cap(),int(r.power)+1)
		news("%s BOUGHT THE %s"%[who.short,item_name(a)])
	for who in shop.cast:
		var r = shop.rival(who.id)
		while r.shelf.size()<2:r.shelf.append(new_part("",45,95))

# "your LAND YACHT" reads better than "your THE LAND YACHT".
func nick(name):
	return name.trim_prefix("THE ")

func item_name(a):
	return shop.cars[shop.index_of(a.id)].name if a.kind=="car" else shop.parts[a.id].name

# ---- trades ------------------------------------------------------------

func my_items():
	var out = []
	for a in p.shelf:out.append({"kind":"part","id":a.id,"uid":a.uid,"cond":a.cond})
	for id in p.owned:
		if shop.can_part_with(id) and not listed(id):out.append({"kind":"car","id":id,"uid":id})
	return out

func their_items(who):
	var r = shop.rival(who)
	while r.shelf.size()<2:r.shelf.append(new_part("",45,95))
	var out = []
	for a in r.shelf:out.append({"kind":"part","id":a.id,"uid":a.uid,"cond":a.cond})
	if not p.owned.has(r.car):out.append({"kind":"car","id":r.car,"uid":r.car,"power":r.power})
	return out

func rival_car_value(who):
	var r = shop.rival(who)
	if r.has("build"):return shop.car_value(r.car,r.build,r.levels)
	var value=shop.cars[shop.index_of(r.car)].price
	return value+roundi(Armor.kit(r.plate).cash*r.plate.hp*0.005)

# Keep a spread even for a friendly rival. Buying and selling the same
# spare back to the same driver cannot print money.
func margin_for(who):
	return maxf(1.0,shop.person(who).greed-0.03*clampf(shop.rival(who).mood,-3,3))

func trade_credit(who,a):
	var favorite=a.kind=="part" and shop.parts[a.id].slot==shop.person(who).taste
	return float(value(a))*(0.92 if favorite else 0.78)

func best_buyer(a):
	var best={"who":"","price":0}
	for c in shop.cast:
		if c.id==p.hero:continue
		var price=5*floori(trade_credit(c.id,a)/margin_for(c.id)/5.0)
		price=mini(price,5*floori(shop.rival(c.id).cash/5.0))
		if price>best.price:best={"who":c.id,"price":price}
	return best

# How the deal looks from the other side of the hood. cash>0 means you pay.
func feeling(who,mine,theirs,cash):
	var gets = maxf(0,cash)
	var gives = maxf(0,-cash)
	if mine!=null:
		var v = trade_credit(who,mine)
		gets+=v
	if theirs!=null:gives+=rival_car_value(who) if theirs.kind=="car" else shop.part_value(theirs)
	if gives<=0:return 9.0 if gets>0 else 0.0
	return gets/(gives*margin_for(who))

func blocked(who,mine,theirs,cash):
	if mine==null and theirs==null:return "PUT SOMETHING ON THE TABLE"
	if mine!=null and find(my_items(),mine.uid)==null:return "THAT ITEM IS NO LONGER AVAILABLE"
	if theirs!=null and find(their_items(who),theirs.uid)==null:return "THEIR OFFER EXPIRED"
	if theirs!=null and theirs.kind=="car" and (mine==null or mine.kind!="car"):return "THEY NEED A CAR TO DRIVE HOME IN"
	if theirs==null and cash>=0:return "WHAT DO YOU WANT FOR IT?"
	if mine==null and cash<0:return "WHAT ARE YOU SELLING?"
	if cash>p.cash:return "YOU DON'T HAVE $%d"%cash
	if -cash>int(shop.rival(who).cash):return "THEY ONLY HAVE $%d"%shop.rival(who).cash
	if theirs!=null and theirs.kind=="part" and (mine==null or mine.kind!="part") and p.shelf.size()>=shop.SHELF_LIMIT:return "YOUR SHELF IS FULL"
	return ""

# 1 deal, 0 no, -1 insulted
func propose(who,mine,theirs,cash):
	if blocked(who,mine,theirs,cash)!="":return 0
	var f = feeling(who,mine,theirs,cash)
	var r = shop.rival(who)
	if f<1.0:
		if f<0.6:r.mood=maxi(-3,int(r.mood)-1)
		shop.save()
		return -1 if f<0.6 else 0
	settle(who,mine,theirs,cash)
	return 1

func settle(who,mine,theirs,cash):
	var r = shop.rival(who)
	p.cash-=cash
	r.cash=int(r.cash)+cash
	r.mood=mini(3,int(r.mood)+1)
	p.deals+=1
	var old = r.car
	if theirs!=null:
		if theirs.kind=="part":
			for a in r.shelf.duplicate():
				if a.uid==theirs.uid:
					r.shelf.erase(a)
					p.shelf.append(a)
		else:claim_ride(r)
	if mine!=null:
		if mine.kind=="part":
			var a = shop.shelf_part(mine.uid)
			p.shelf.erase(a)
			r.shelf.push_front(a)
			while r.shelf.size()>4:r.shelf.pop_back()
		else:
			give_ride(r,mine.id)
			# Whatever they were driving goes straight onto Touchlist.
			if theirs==null or theirs.kind!="car":
				p.market.ads=p.market.ads.filter(func(a):return a.kind!="car" or a.id!=old)
				if ads("car").size()>=CAR_ADS:p.market.ads.erase(ads("car").back())
				p.market.ads.push_front(car_ad(old))
	shop.save()

# ---- mail --------------------------------------------------------------

func find(list,uid):
	for a in list:
		if a.uid==uid:return a
	return null

func valid(m):
	if m.who==p.hero:return false
	if m.kind=="duel":
		var r=shop.rival(m.who)
		if m.pink:return p.owned.size()>1 and not p.owned.has(r.car) and m.get("prize",r.car)==r.car
		if m.get("parts",false):return shop.shelf_part(m.want)!=null and find(r.shelf,m.give)!=null
		return m.stake>=0 and r.cash>=m.stake
	if m.want!="" and find(my_items(),m.want)==null:return false
	return m.give=="" or find(their_items(m.who),m.give)!=null

func write_mail():
	var pool = shop.cast.filter(func(c):return c.id!=p.hero and p.mail.filter(func(m):return m.who==c.id).is_empty())
	if pool.is_empty():return
	var c = any(pool)
	var r = shop.rival(c.id)
	var m = {"uid":shop.serial(),"who":c.id,"kind":"offer","want":"","give":"","cash":0,"pink":false,"stake":0,"track":0,"life":3}
	var roll = rng.randf()
	var mine = my_items()
	if roll<0.40 or mine.is_empty():
		m.kind="duel"
		m.track=rng.randi()%shop.tracks.size()
		for i in shop.tracks.size():
			if shop.tracks[i].id==c.town:m.track=i
		m.pink=rng.randf()<0.25 and p.owned.size()>1 and not p.owned.has(r.car)
		if m.pink:m.prize=r.car
		else:
			var bets=[50,100,150,250].filter(func(b):return b<=r.cash)
			if bets.is_empty():return
			m.stake=any(bets)
	else:
		# Nobody bothers writing unless they can make a respectable offer.
		var fits = mine.filter(func(x):return value(x)*0.8<=r.cash)
		if fits.is_empty():return
		var a = any(fits)
		m.want=a.uid
		var worth = value(a)
		if a.kind=="part" and roll<0.72:
			var b = any(their_items(c.id).filter(func(x):return x.kind=="part"))
			m.give=b.uid
			m.cash=snappedi(int((shop.part_value(b)-worth)*rng.randf_range(0.7,1.1)),5)
			if m.cash<0:m.cash=-mini(int(r.cash),-m.cash)
		else:m.cash=-maxi(10,mini(int(r.cash),snappedi(int(worth*rng.randf_range(0.80,1.16)),5)))
	p.mail.push_front(m)

func accept(m):
	if not valid(m):return "THAT DEAL IS OFF"
	var mine = find(my_items(),m.want)
	var theirs = find(their_items(m.who),m.give)
	var stop = blocked(m.who,mine,theirs,int(m.cash))
	if stop!="":return stop
	p.mail.erase(m)
	settle(m.who,mine,theirs,int(m.cash))
	return ""

# ---- grudge matches ----------------------------------------------------

func record(who):
	return p.records.get(who,[0,0])

func challenge(who,track,kind,stake,my_part,their_part):
	var r=shop.rival(who)
	return {"kind":"duel","who":who,"track":track,"pink":kind==2,"parts":kind==1,
		"stake":stake if kind==0 else 0,"want":my_part.uid if my_part!=null and kind==1 else "",
		"give":their_part.uid if their_part!=null and kind==1 else "","car":shop.base().id,"prize":r.car,"sent":true}

func duel_reason(m):
	if not p.duel.is_empty():return "FINISH YOUR RACE FIRST"
	if m.kind!="duel" or m.stake<0 or ((m.pink or m.get("parts",false)) and m.stake!=0):return "INVALID STAKE"
	if shop.person(m.who).is_empty() or p.hero==m.who:return "PICK ANOTHER RIVAL"
	if m.track<0 or m.track>=shop.tracks.size():return "PICK A TRACK"
	if m.get("car",shop.base().id)!=shop.base().id:return "YOUR RIDE CHANGED"
	var r=shop.rival(m.who)
	if m.get("prize",r.car)!=r.car:return "THEIR RIDE CHANGED"
	if m.pink:
		if not shop.can_part_with(shop.base().id):return "KEEP YOUR LAST CAR AND YOUR TOUR CAR"
		if listed(shop.base().id):return "PULL YOUR AD FIRST"
		if p.owned.has(r.car):return "YOU OWN THEIR MODEL. TRY ANOTHER RIVAL"
	elif m.get("parts",false):
		if m.want=="":return "PUT A SPARE PART ON YOUR SHELF FIRST"
		if p.shelf.size()>=shop.SHELF_LIMIT:return "MAKE ROOM FOR THE PRIZE"
	elif m.stake>r.cash:return "%s ONLY HAS $%d"%[shop.person(m.who).short,r.cash]
	if p.cash<m.stake:return "NEED $%d TO COVER THE BET"%m.stake
	if not valid(m):return "THAT DEAL IS OFF"
	return ""

# Same terms always get the same answer this night. Better stakes, matching
# their favorite part and offering home turf change the decision.
func refusal(m):
	var c=shop.person(m.who)
	var r=shop.rival(m.who)
	var home=shop.tracks[int(m.track)].id==c.town
	var history=record(m.who)
	var nerve=1.02-(c.greed-1.0)+0.035*r.mood+(0.15 if home else 0.0)
	nerve+=clampf((history[1]-history[0])*0.04,-0.12,0.12)
	if m.pink:
		if shop.car_value(m.car)*nerve<rival_car_value(m.who)*0.70:return "Bring a more valuable car or try my home track."
	elif m.parts:
		var a=shop.shelf_part(m.want)
		var b=find(r.shelf,m.give)
		var bonus=1.30 if shop.parts[a.id].slot==c.taste else 1.0
		if shop.part_value(a)*bonus*nerve<shop.part_value(b)*0.81:return "Put up a better part or ask for less."
	elif m.stake>maxf(25.0,r.cash*clampf(nerve-0.38,0.25,0.95)):
		return "Try a smaller bet." if home else "Lower the bet or race me back home."
	return ""

func open_duel(m):
	if duel_reason(m)!="":return false
	if m.get("sent",false) and refusal(m)!="":return false
	p.mail.erase(m)
	p.cash-=int(m.stake)
	p.duel=m.duplicate()
	shop.save()
	return true

func claim_ride(r):
	var ride=r.get("build",{"faults":[],"parts":{}})
	ride.plate=r.plate
	shop.add_car(r.car,ride,r.get("levels",[0,0,0]))
	r.erase("build")
	r.erase("levels")
	r.plate=Armor.fresh(0)

func give_ride(r,id):
	r.car=id
	r.plate=shop.plates(id)
	r.build=shop.ride(id)
	r.levels=shop.tune_of(id)
	delist(id)
	shop.remove_car(id)

func close_duel(won):
	var m=p.duel
	p.duel={}
	if m.is_empty():return ""
	var c=shop.person(m.who)
	var r=shop.rival(m.who)
	var history=record(m.who)
	history[0 if won else 1]+=1
	p.records[m.who]=history
	var say=""
	if won:p.duels+=1
	if m.get("parts",false):
		var list=r.shelf if won else p.shelf
		var a=find(list,m.give if won else m.want)
		if a!=null:
			list.erase(a)
			if won:p.shelf.append(a)
			else:r.shelf.push_front(a)
			say=("WON  " if won else "LOST  ")+shop.parts[a.id].name+"  /  %d%%"%a.cond
	elif m.pink:
		if won:
			var prize=r.car
			claim_ride(r)
			var spare=shop.cars.filter(func(x):return x.id!=prize and not p.owned.has(x.id))
			r.car=any(spare).id if not spare.is_empty() else c.car
			r.power=maxi(0,int(r.power)-2)
			say="YOU WON THE PINK SLIP TO %s"%shop.cars[shop.index_of(prize)].name
		elif shop.can_part_with(shop.base().id):
			var lost=shop.base()
			give_ride(r,lost.id)
			say="%s DROVE HOME IN YOUR %s"%[c.short,nick(lost.name)]
	elif m.stake==0:
		say="BRAGGING RIGHTS GO TO "+("YOU" if won else c.short)
	elif won:
		r.cash-=int(m.stake)
		p.cash+=int(m.stake)*2
		say="YOU TOOK $%d OFF %s"%[m.stake,c.short]
	else:
		r.cash=int(r.cash)+int(m.stake)
		say="%s KEEPS YOUR $%d"%[c.short,m.stake]
	news(say)
	shop.save()
	return say
