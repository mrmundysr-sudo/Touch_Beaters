extends RefCounted
# TOUCHLIST. A small offline economy: classified ads, haggling, rivals who
# shop the same ads, trades and grudge matches. The clock is races finished.
# Nothing here touches the network.

const CAR_ADS = 6
const PART_ADS = 12
const AD_LIMIT = 6
const MAIL_LIMIT = 5
const OFFERS = [0.90,0.78,0.62]
const ASKING = [0.75,1.0,1.35]
const ODDS = [0.90,0.55,0.20]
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

func stock():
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

func part_ad():
	var a = new_part()
	var price = maxi(20,snappedi(int(shop.part_value(a)*rng.randf_range(0.76,1.30)),5))
	return {"uid":a.uid,"kind":"part","id":a.id,"cond":a.cond,"price":price,"was":price,
		"seller":rng.randi()%copy.sellers.size(),"town":rng.randi()%shop.tracks.size(),"line":rng.randi()%copy.part_lines.size(),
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
	if p.cash<a.price:return "NEED $%d MORE"%(int(a.price)-p.cash)
	if a.kind=="part" and p.shelf.size()>=shop.SHELF_LIMIT:return "YOUR SHELF IS FULL"
	if a.kind=="car" and p.owned.has(a.id) and p.shelf.size()+2>shop.SHELF_LIMIT:return "NEED SHELF SPACE"
	return ""

func inspect(a):
	if a.kind!="car" or a.seen or p.cash<INSPECT:return false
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
func haggle(a,step):
	if a.firm:return [false,any(copy.firm),true]
	var offer = snappedi(int(a.price*OFFERS[step]),5)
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
	var budget = shop.cars[shop.index_of(a.id)].price*0.55
	var pool = shop.parts.values().filter(func(b):return b.price<=maxf(130.0,budget))
	while out.size()<2:out.append(new_part(any(pool).id,45,88))
	return out.slice(0,2)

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
	return maxi(5,snappedi(int(value(item)*0.40),5))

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

func tick(places=[]):
	p.market.night=int(p.market.night)+1
	for i in places.size():
		if places[i]!="you":
			var r = shop.rival(places[i])
			r.cash=mini(2500,int(r.cash)+[150,110,85,65,50][i])
	sell_mine()
	rivals_shop()
	for a in p.market.ads.duplicate():
		a.age+=1
		# Stale ads drop their price, then vanish.
		if a.age>=a.life:p.market.ads.erase(a)
		elif a.age>=2 and not a.firm:a.price=maxi(20,snappedi(int(a.price*0.94),5))
	stock()
	for m in p.mail.duplicate():
		m.life-=1
		if m.life<=0 or not valid(m):p.mail.erase(m)
	if p.hero!="" and p.mail.size()<MAIL_LIMIT and rng.randf()<0.62:write_mail()
	wear()
	shop.save()

func wear():
	# Aftermarket parts lose a little edge. They never fail.
	var r = shop.ride(shop.base().id)
	for slot in r.parts:
		r.parts[slot].cond=maxi(35,int(r.parts[slot].cond)-rng.randi_range(0,2))

func sell_mine():
	for a in p.market.mine.duplicate():
		a.age+=1
		if a.kind=="car" and (not shop.can_part_with(a.id)):
			if not p.owned.has(a.id):p.market.mine.erase(a)
			continue
		if rng.randf()<ODDS[int(a.step)]:
			p.market.mine.erase(a)
			p.cash+=int(a.price)
			p.flips+=1
			news("SOLD! YOUR %s   +$%d"%[nick(item_name(a)),a.price])
			if a.kind=="car":shop.remove_car(a.id)

func rivals_shop():
	for who in shop.cast:
		if who.id==p.hero or rng.randf()>0.20:continue
		var r = shop.rival(who.id)
		var picks = ads("part").filter(func(a):return a.price<=r.cash and a.price>=90)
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
		if shop.can_part_with(id):out.append({"kind":"car","id":id,"uid":id})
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
	return shop.cars[shop.index_of(r.car)].price+int(r.power)*45

# How the deal looks from the other side of the hood. cash>0 means you pay.
func feeling(who,mine,theirs,cash):
	var c = shop.person(who)
	var r = shop.rival(who)
	var gets = maxf(0,cash)
	var gives = maxf(0,-cash)
	if mine!=null:
		var v = float(value(mine))
		if mine.kind=="part" and shop.parts[mine.id].slot==c.taste:v*=1.25
		gets+=v
	if theirs!=null:gives+=rival_car_value(who) if theirs.kind=="car" else shop.part_value(theirs)
	if gives<=0:return 9.0 if gets>0 else 0.0
	return gets/(gives*(c.greed-0.03*clampf(r.mood,-3,3)))

func blocked(who,mine,theirs,cash):
	if mine==null and theirs==null:return "PUT SOMETHING ON THE TABLE"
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
		else:shop.add_car(old,{"faults":[],"parts":{}})
	if mine!=null:
		if mine.kind=="part":
			var a = shop.shelf_part(mine.uid)
			p.shelf.erase(a)
			r.shelf.push_front(a)
			while r.shelf.size()>4:r.shelf.pop_back()
		else:
			r.car=mine.id
			delist(mine.id)
			shop.remove_car(mine.id)
			# Whatever they were driving goes straight onto Touchlist.
			if theirs==null or theirs.kind!="car":
				p.market.ads=p.market.ads.filter(func(a):return a.kind!="car" or a.id!=old)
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
		if not m.pink:return true
		return p.owned.size()>1 and not p.owned.has(shop.rival(m.who).car)
	if m.want!="" and find(my_items(),m.want)==null:return false
	return m.give=="" or find(their_items(m.who),m.give)!=null

func write_mail():
	var pool = shop.cast.filter(func(c):return c.id!=p.hero and p.mail.filter(func(m):return m.who==c.id).is_empty())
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
		m.stake=0 if m.pink else [50,100,150,250][mini(3,rng.randi()%4)]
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

func duel_reason(m):
	if not valid(m):return "THAT DEAL IS OFF"
	if m.pink and not shop.can_part_with(shop.base().id):return "PICK A CAR YOU CAN LOSE"
	if p.cash<m.stake:return "NEED $%d TO COVER THE BET"%m.stake
	return ""

func open_duel(m):
	p.mail.erase(m)
	p.cash-=int(m.stake)
	p.duel=m.duplicate()
	shop.save()

func close_duel(won):
	var m = p.duel
	p.duel={}
	if m.is_empty():return ""
	var c = shop.person(m.who)
	var r = shop.rival(m.who)
	var say = ""
	if won:
		p.duels+=1
		if m.pink:
			var prize = r.car
			shop.add_car(prize,{"faults":[],"parts":{}})
			# They limp home in whatever nobody else is using.
			var spare = shop.cars.filter(func(x):return x.id!=prize and not p.owned.has(x.id))
			r.car=any(spare).id if not spare.is_empty() else c.car
			r.power=maxi(0,int(r.power)-2)
			say="YOU WON THE PINK SLIP TO %s"%shop.cars[shop.index_of(prize)].name
		else:
			p.cash+=int(m.stake)*2
			say="YOU TOOK $%d OFF %s"%[m.stake,c.short]
	elif m.pink and shop.can_part_with(shop.base().id):
		var lost = shop.base()
		r.car=lost.id
		delist(lost.id)
		shop.remove_car(lost.id)
		say="%s DROVE HOME IN YOUR %s"%[c.short,nick(lost.name)]
	else:
		r.cash=int(r.cash)+int(m.stake)
		say="%s KEEPS YOUR $%d"%[c.short,m.stake]
	news(say)
	shop.save()
	return say
