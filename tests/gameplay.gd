extends SceneTree

# Run in a clean XDG_DATA_HOME. User saves must never be test fixtures.
const Heat=preload("res://game/heat.gd")
const Garage=preload("res://game/garage.gd")
var app
var failures=0
var totals = [0,0,0,0,0]
var runs=0
var by_pace=[[0,0,0,0,0],[0,0,0,0,0],[0,0,0,0,0]]
var podiums=0
var rescues=0
var total_hits=0
var saved_seed = 10903

func verify(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	if OS.get_environment("BEATERS_TEST_PROFILE")!="isolated" or not OS.get_cmdline_user_args().has("--smoke"):
		printerr("Use the isolated profile test runner.")
		quit(2)
		return
	call_deferred("run")

func test_driving():
	for car in app.garage.cars.size():
		app.profile.driver=car
		for circuit in app.garage.tracks:
			app.profile.track=app.garage.tracks.find(circuit)
			for difficulty in 3:
				var sim=Heat.new(circuit,app.lineup(),[0,0,0],{"difficulty":difficulty,"assist":true},false,saved_seed+runs)
				var steer=0.0
				var boost=false
				var prev=sim.player.s
				for i in 4200:
					var driver=sim.player
					var turn=sim.road.tangent(driver.s).angle_to(sim.road.tangent(driver.s+68))
					# Binary thumb tap inputs with finite reaction time, no privileged path switching.
					if i%9==0:
						steer=signf(turn) if absf(turn)>0.239 and absf(driver.lane)<34 else 0.0
					boost=(i%45==0 and i>=80 and absf(turn)<0.26)
					sim.tick([steer,false,boost,1.0])
					for event in sim.events:
						if event[0]=="rescue":rescues+=1
					verify(driver.p.is_finite() and driver.v.is_finite(),"finite coordinates")
					verify(absf(driver.s-prev)<65,"no jumps between branches of the eight")
					prev=driver.s
					verify(driver.boost>=-0.01 and driver.boost<=3,"boost in bounds")
					if sim.complete:break
				verify(sim.complete and sim.results.size()==5 and sim.player.lap==3,"complete "+circuit.id)
				total_hits+=sim.player.hits
				if sim.rank<=3:podiums+=1
				totals[sim.rank-1]+=1
				by_pace[difficulty][sim.rank-1]+=1
				runs+=1

	app.profile.track=0
	print("Binary steering heats ",runs," placements ",totals," podiums ",podiums," hits ",total_hits," rescues ",rescues)
	print("Finishes by pace  ",by_pace)

func test_contact():
	var sim=Heat.new(app.garage.tracks[2],app.garage.cars,[0,0,0],app.profile)
	var a=sim.player
	var b=sim.cars[1]
	a.p=Vector2(640,350)
	b.p=a.p+Vector2(41,0)
	a.rot=0
	b.rot=0
	a.v=Vector2(250,0)
	b.v=Vector2.ZERO
	a.z=17
	sim.contact(a,b)
	verify(a.hits==0,"airborne cars clear other cars")
	a.z=0
	sim.contact(a,b)
	verify(b.v.x>0 and a.hits==1 and a.boost>1.0,"shove earns boost and transfers speed")
	var r=sim.road
	var crossing=Vector2(640,350)
	var near=[]
	for i in r.count:
		if r.points[i].distance_to(crossing)<5:near.append(r.step*i)
	verify(near.size()>=2 and near.back()-near.front()>r.length*0.35,"crossing distinct")
	for d in near:
		verify(absf(r.project(crossing,d)-d)<6,"crossing route remains local")

func test_bodies():
	var models = {}
	for car in app.garage.cars:
		models[car.id]=car
		var sprite = car.sprite.get_image()
		verify(sprite.detect_alpha()!=Image.ALPHA_NONE,car.id+" transparent sprite")
		var s = car.race_size
		verify(is_equal_approx(s.x/s.y,car.sprite.get_size().aspect()),car.id+" correct proportions")
		verify(s.y>=40 and s.y<=60 and s.x<=32,car.id+" fits starting grid")
		var anchors = car.get("lamps",{"x":0.3,"y":0.05})
		verify(anchors.x>0 and anchors.x<0.5 and anchors.y>0 and anchors.y<0.55,car.id+" light position")
	verify(models.boat.race_size.y>models.wedge.race_size.y and models.wedge.race_size.y>models.jar.race_size.y,"body lengths")
	verify(models.boat.trim.size()==3 and models.boat.trim[1].y>models.boat.race_size.y*0.40,"chrome reaches rear deck")
	app.action("garage")
	app.action("lineup")
	verify(app.state=="lineup","open lineup")
	app.action("lamps")
	app.advance(0.4)
	verify(app.lamp_lift==1.0,"lights raised")
	app.action("lamps")
	app.advance(0.4)
	verify(app.lamp_lift==0.0,"lights lowered")
	app.action("pick4")
	verify(app.state=="garage" and app.garage.active().id=="wedge","lineup picks a car")
	app.back()
	verify(app.state=="home","lineup keeps garage return path")

func test_garage():
	app.profile.driver=2
	app.garage.edit()
	var img=app.garage.cars[1].portrait.get_image()
	img.save_jpg("user://test.jpg",0.91)
	verify(app.garage.import_picture("user://test.jpg"),"load JPEG")
	verify(not app.garage.draft.cutout and app.garage.palette.size()==10,"photo paint")
	verify(not app.garage.import_picture("user://missing.webp"),"no photo loss on read failure")
	var body=app.garage.cars[0].sprite.get_image()
	body.save_png("user://race.png")
	verify(app.garage.import_picture("user://race.png") and app.garage.draft.cutout,"transparent car")
	app.garage.draft.name="MORNING RUN"
	app.garage.refresh()
	verify(app.garage.commit(),"save car")
	var restored=Garage.new()
	verify(restored.active().name=="MORNING RUN" and restored.active().sprite.get_height()==250,"custom car reload")
	var custom = restored.active()
	var bounds = body.get_used_rect().size
	verify(absf(custom.race_size.aspect()-bounds.aspect())<0.006,"custom cutout aspect preserved")
	verify(custom.trim.is_empty() and custom.lamps.type=="beam","no stock trim or bulbs on imported art")
	app.action("garage")
	app.action("lineup")
	app.action("pick2")
	verify(app.garage.active().name=="MORNING RUN","reselecting owned car preserves custom build")
	app.back()
	app.profile.cash=999
	for i in 3:verify(app.garage.buy(0),"buy")
	verify(not app.garage.buy(0) and app.profile.cash==324,"limit and price")

func test_liveries():
	app.action("garage")
	for i in 5:
		app.action("pick"+str(i))
		app.action("custom")
		var key=["07","101","0","34","999"][i]
		app.number_input.text=key
		app.number_input.text_changed.emit(key)
		app.garage.set_paint("f2c684")
		app.action("stripe")
		app.action("accent")
		verify(app.garage.custom_car.number==key and app.garage.custom_car.paint=="f2c684","immediate paint and race number")
		if i==0:
			app.action("number_up")
			verify(app.garage.draft.number=="08","preserve leading zero")
			app.action("number_down")
		if i==4:
			app.action("number_up")
			verify(app.garage.draft.number=="0","number wraps")
			app.garage.set_number("9x9!90")
		app.action("save")
		verify(app.garage.active().number==key,"save paint")
	app.action("personal")
	verify(app.garage.active().number=="82","factory finish")
	app.action("personal")
	app.action("custom")
	app.garage.set_number("98")
	app.back()
	verify(app.garage.active().number=="999","cancel leaves saved number")
	var loaded=Garage.new()
	verify(loaded.car_at(0).stripe==1 and loaded.car_at(0).accent=="091821","stripe and trim persist")
	verify(loaded.car_at(0).number=="07" and loaded.car_at(4).number=="999","garage restore")
	app.action("pick2")
	app.back()

func test_bombs():
	var settings={"difficulty":1,"assist":true,"bombs":2}
	var controls=[0.0,false,false,1.0]
	for track in app.garage.tracks:
		var sim=Heat.new(track,app.lineup(),[0,0,0],settings,false,123)
		var alt=Heat.new(track,app.lineup(),[0,0,0],settings,false,369)
		verify(sim.drops.size()==2 and sim.drops[0].pos!=alt.drops[0].pos,"randomized pickups")
		for d in sim.drops:
			verify(d.life>0,"placed on road")
			for can in sim.cans:verify(can.pos.distance_to(d.pos)>=78,"clear of nitro")
		var drop=sim.drops[0]
		drop.pos=sim.player.p
		sim.bombs=99
		sim.tick(controls)
		verify(sim.bombs==99 and drop.life>0,"full rack does not consume pickup")
		sim.bombs=98
		sim.tick(controls)
		verify(sim.bombs==99 and drop.wait>0 and drop.life<=0,"pickup goes on cooldown")
		drop.wait=0.001
		sim.tick(controls)
		verify(drop.life>0 and drop.pos.distance_to(sim.player.p)>150,"relocated pickup")
		sim.cars[4].safe=0.3
		sim.tick(controls,true)
		verify(sim.bombs==98 and sim.blast_count==3 and sim.cars[1].stun>1.1,"blast hits nearby rivals")
		verify(sim.cars[4].stun==0 and sim.player.stun==0,"player and respawn immune")
		sim.tick(controls,true)
		verify(sim.bombs==98,"single use during cooldown")
		for j in 86:sim.tick(controls)
		verify(sim.cars[1].stun==0 and sim.cars[1].v.length()>5,"opponents drive again")
		sim.blast_wait=0
		for j in range(1,5):sim.cars[j].safe=0.2
		sim.tick(controls,true)
		verify(sim.blast_wait==0 and sim.bombs==98,"no waste when out of range")
		var solo=Heat.new(track,app.lineup(),[0,0,0],settings,true,123)
		solo.tick(controls,true)
		verify(solo.bombs==2 and solo.drops.is_empty(),"no solo drops")
	var g=app.garage
	g.profile.cash=50
	verify(g.profile.bombs==2 and g.bomb_capacity()==2,"new inventory")
	verify(not g.buy_bombs(-1) and not g.buy_bombs(3) and g.profile.cash==50,"purchase checks")
	g.profile.cash=2500
	app.action("garage")
	app.action("bomb_shop")
	app.action("max")
	app.action("purchase")
	verify(g.profile.bombs==99 and g.profile.cash==75 and not g.buy_bombs(1),"purchase cap")
	verify(Garage.new().profile.bombs==99,"reload stock")
	app.back()
	print("Bomb purchases, pickups, stun, recovery, solo and capacity checked.")

func test_parts():
	var g=app.garage
	var stock=Heat.new(g.tracks[0],[g.cars[0],g.cars[1]],[0,0,0],app.profile,false,5)
	verify(stock.cars.size()==2 and stock.rank==2 and stock.player.burst==0.70 and stock.player.land==0.36,"stock physics unchanged")
	app.action("pick0")
	var plain=g.rating("boat")
	for id in ["e6","g5","t5","s5","n5","b5"]:g.profile.shelf.append({"uid":g.serial(),"id":id,"cond":100})
	app.action("garage")
	app.action("m_bench")
	verify(app.state=="workbench","open workbench")
	for i in 6:
		app.action("m_slot:%d"%i)
		app.action("m_fit:0")
	verify(g.profile.shelf.is_empty() and g.ride("boat").parts.size()==6 and g.rating("boat")>plain+60,"six slots fitted")
	var built=Heat.new(g.tracks[0],app.lineup(),[3,3,3],app.profile,false,5)
	verify(built.player.speed>stock.player.speed+20 and built.player.grip>stock.player.grip and built.player.burst>0.9,"parts reach the track")
	# The fastest boat money can buy still has to lap every course.
	for t in g.tracks:
		var sim=Heat.new(t,app.lineup(),[3,3,3],{"difficulty":2,"assist":true},false,77)
		var saves=0
		for i in 4200:
			var turn=sim.road.tangent(sim.player.s).angle_to(sim.road.tangent(sim.player.s+72))
			sim.tick([clampf(turn*0.78,-1,1),false,absf(turn)<0.2 and i>70,1.0])
			for e in sim.events:
				if e[0]=="rescue":saves+=1
			if sim.complete:break
		verify(sim.complete and saves<3,"full build laps "+t.id)
	app.action("m_strip")
	verify(g.profile.shelf.size()==1 and g.profile.shelf[0].id=="b5","take a part off")
	g.ride("boat").parts.clear()
	g.profile.shelf.clear()
	g.ride("boat").faults=["gasket","bald"]
	verify(g.rating("boat")<plain,"faults hurt")
	g.profile.cash=0
	verify(not g.repair("gasket"),"repairs need cash")
	g.profile.cash=2000
	app.action("m_fix:0")
	app.action("m_fix:0")
	verify(g.ride("boat").faults.is_empty() and g.profile.cash<2000,"repairs")
	app.back()
	verify(app.state=="garage","bench returns to garage")
	app.back()

func test_market():
	var g=app.garage
	var mk=app.dealer.market
	verify(mk.ads("car").size()==6 and mk.ads("part").size()==12,"full board")
	var seen={}
	for i in 60:
		mk.tick()
		var here={}
		for a in mk.ads("car"):
			seen[a.id]=true
			verify(not here.has(a.id),"no duplicate cars on one night")
			here[a.id]=true
			verify(a.price>=20,"sane price")
		verify(mk.ads("part").size()==12,"parts restocked")
	verify(seen.size()>=12,"cars come and go")
	g.profile.mail.clear()
	# Buy a car with something wrong with it, honestly described and otherwise.
	var ad=mk.car_ad("hearse")
	ad.faults=["plugs"]
	ad.hidden=["rust","wasps"]
	mk.p.market.ads.push_front(ad)
	g.profile.cash=0
	app.action("m_open")
	verify(app.state=="touchlist","open touchlist")
	app.action("m_ad:0")
	verify(app.state=="listing" and app.dealer.ad==ad,"open ad")
	app.action("m_buy")
	verify(not g.profile.owned.has("hearse"),"no credit")
	g.profile.cash=5000
	var before=ad.price
	app.action("m_inspect")
	verify(ad.seen and ad.hidden.is_empty() and ad.faults.size()==3 and ad.price<before,"inspection finds problems and cuts the price")
	ad.flex=-1.0
	before=ad.price
	app.action("m_offer:2")
	verify(ad.price<before*0.7 and ad.firm,"lowball accepted")
	var cash=g.profile.cash
	app.action("m_buy")
	verify(g.profile.owned.has("hearse") and g.profile.cash==cash-int(ad.price) and g.ride("hearse").faults.size()==3,"bought with its problems")
	verify(app.state=="touchlist" and mk.ad(ad.uid)==null,"ad removed")
	var twin=mk.car_ad("hearse")
	twin.parts={}
	var shelf=g.profile.shelf.size()
	mk.p.market.ads.push_front(twin)
	mk.buy(twin)
	verify(g.profile.shelf.size()==shelf+2 and g.profile.owned.count("hearse")==1,"second copy is stripped for parts")
	var stiff=mk.part_ad()
	stiff.flex=1.0
	mk.p.market.ads.append(stiff)
	mk.haggle(stiff,0)
	mk.haggle(stiff,0)
	verify(stiff.firm and stiff.price>=20,"seller digs in after two tries")
	verify(Garage.new().profile.owned.has("hearse"),"garage growth persists")
	# Selling
	app.action("m_tab:2")
	app.action("m_pick:0")
	app.action("m_step:0")
	app.action("m_post")
	verify(g.profile.market.mine.size()==1 and g.profile.shelf.size()==shelf+1,"post an ad")
	app.action("m_pull:0")
	verify(g.profile.market.mine.is_empty() and g.profile.shelf.size()==shelf+2,"pull an ad")
	mk.post({"kind":"car","id":"hearse"},0)
	verify(mk.listed("hearse") and not mk.can_sell({"kind":"car","id":"hearse"}),"car listed once")
	cash=g.profile.cash
	for i in 40:
		if g.profile.owned.has("hearse"):mk.sell_mine()
	verify(not g.profile.owned.has("hearse") and g.profile.cash>cash,"car sells")
	# Trades respect value, wallets and the need for a ride home.
	var them=mk.their_items("dot")
	var swap=mk.my_items()[0]
	g.rival("dot").cash=100
	verify(mk.blocked("dot",swap,null,-500)!="","rival wallet limit")
	verify(mk.blocked("dot",null,them.back(),0)!="" ,"a car needs a car")
	verify(mk.propose("dot",null,them[0],0)==-1 or mk.propose("dot",null,them[0],0)==0,"nothing for nothing")
	g.profile.cash=5000
	verify(mk.propose("dot",null,them[0],3000)==1 and g.shelf_part(them[0].uid)!=null,"buy a part from a rival")
	var ride=g.rival("rosa").car
	g.profile.cash=9000
	verify(mk.propose("rosa",{"kind":"car","id":"jar","uid":"jar"},{"kind":"car","id":ride,"uid":ride},2500)==1,"trade cars")
	verify(g.profile.owned.has(ride) and not g.profile.owned.has("jar") and g.rival("rosa").car=="jar","cars change hands")
	verify(g.rival_entry("rosa").id=="jar" and g.rival_entry("rosa").number=="33","rival races the traded car in their colors")
	verify(mk.propose("rosa",{"kind":"car","id":ride,"uid":ride},{"kind":"car","id":"jar","uid":"jar"},2500)==1,"trade back")
	app.action("m_tab:3")
	app.action("m_who:1")
	app.action("m_mine:1")
	app.action("m_even")
	verify(app.dealer.cash==0 or mk.feeling(app.dealer.who,app.dealer.my_side(),app.dealer.their_side(),app.dealer.cash)>=1.0,"what would it take")
	app.action("m_shake")
	for i in 60:
		mk.write_mail()
		if g.profile.mail.is_empty():continue
		var m=g.profile.mail[0]
		verify(mk.valid(m) and m.who!=g.profile.hero,"valid letter")
		if m.kind!="duel":mk.accept(m)
		g.profile.mail.clear()
	verify(g.profile.cash>=0 and g.profile.owned.size()>0,"never broke by accident")
	for id in ["boat","mule","suit","jar","wedge"]:
		if not g.profile.owned.has(id):g.add_car(id,{"faults":[],"parts":{}})
	app.back()
	print("Touchlist ads, haggling, inspection, repairs, resale, trades and mail checked.")

func test_cast():
	var g=app.garage
	verify(g.cast.size()==26,"26 drivers")
	for t in g.tracks:
		verify(g.cast.filter(func(c):return c.town==t.id).size()==2,"two drivers from "+t.town)
	for c in g.cast:
		verify(g.index_of(c.car)>=0 and c.face!=null and c.hits.size()==3,"driver card "+c.id)
	for at in g.tracks.size():
		for turn in 9:
			var ids=g.pick_field(at,turn)
			var unique={}
			for id in ids:unique[id]=true
			verify(unique.size()==4 and not ids.has(g.profile.hero),"four different rivals")

func duel(m,win):
	app.start_duel(m)
	verify(app.heat.cars.size()==2 and app.state=="race","one on one")
	app.countdown=0
	app.heat.player.s=app.heat.road.length*3-(30 if win else 900)
	if win:
		app.heat.player.lap=2
		app.heat.player.max_s=app.heat.player.s
		app.heat.player.p=app.heat.road.pos(app.heat.player.s)
		app.heat.player.rot=app.heat.road.tangent(app.heat.player.s).angle()
		app.heat.player.v=app.heat.road.tangent(app.heat.player.s)*200
		while app.state=="race" and app.heat.time<20:app.race_tick(1.0/60)
	else:
		app.action("pause")
		app.action("quit")

func test_duels():
	var g=app.garage
	g.profile.cash=500
	g.rival("ray").cash=260
	var m={"uid":"q","who":"ray","kind":"duel","want":"","give":"","cash":0,"pink":false,"stake":100,"track":1,"life":3}
	duel(m,true)
	verify(app.state=="finish" and app.heat.rank==1 and g.profile.cash>=600 and app.verdict!="","win a bet")
	app.set_state("result")
	app.action("go")
	verify(app.mode==app.Quick and app.state=="events","back to race night")
	var cash=g.profile.cash
	duel(m,false)
	verify(g.profile.cash==cash-100 and app.state=="events" and g.profile.duel.is_empty(),"walking away forfeits the bet")
	m.pink=true
	m.stake=0
	g.rival("ray").car="stepside"
	if g.profile.owned.has("stepside"):g.remove_car("stepside")
	duel(m,true)
	verify(g.profile.owned.has("stepside") and g.rival("ray").car!="stepside","win a pink slip")
	app.set_state("events")
	g.select_car(g.index_of("stepside"))
	duel(m,false)
	verify(not g.profile.owned.has("stepside") and g.rival("ray").car=="stepside" and g.owns(g.profile.driver),"lose a pink slip")
	g.profile.duel={"stake":70}
	g.save()
	verify(Garage.new().profile.cash==g.profile.cash+70,"interrupted bets are refunded")
	g.profile.duel={}
	g.save()
	app.set_state("home")
	print("Bets, pink slips, forfeits and refunds checked.")

func test_old_save():
	var keep=FileAccess.get_file_as_string("user://profile.json")
	var file=FileAccess.open("user://profile.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"cash":321,"driver":3,"track":2,"tunes":{"jar":[2,1,0]},"starts":4,
		"cup":{"next":2,"driver":3,"custom":false,"points":{"jar":17,"boat":20,"mule":8,"suit":10,"wedge":6},"wins":{"jar":1}}}))
	file.close()
	var old=Garage.new()
	verify(old.profile.cash==321 and old.owned_cars().size()==5 and old.tune()[0]==2,"0.1 garage survives")
	verify(old.tour_length()==5 and old.profile.cup.points.you==17 and old.profile.cup.points.size()==5 and old.profile.cup.field.size()==4,"tour in progress survives")
	file=FileAccess.open("user://profile.json",FileAccess.WRITE)
	file.store_string(keep)
	file.close()

func test_flow():
	app.action("race")
	verify(app.state=="cast","first launch asks for a driver")
	app.action("m_face:4")
	app.action("m_hero")
	verify(app.state=="events" and app.profile.hero=="goober","driver picked")
	app.profile.hero=""
	app.action("cup")
	app.action("go")
	verify(app.state=="help","first race instructions")
	app.action("helpdone")
	app.countdown=0
	app.controls=[[Rect2(10,600,120,100),"left"],[Rect2(1000,600,160,100),"nitro"]]
	app.pointer(0,app.to_global(Vector2(60,630)),true)
	app.pointer(1,app.to_global(Vector2(1080,630)),true)
	app.controls.append([Rect2(500,600,100,100),"detonate"])
	app.pointer(2,app.to_global(Vector2(550,630)),true)
	app.race_tick(1.0/60)
	verify(app.profile.bombs==98 and Garage.new().profile.bombs==98,"spending persists during race")
	verify(app.held("left") and app.heat.player.nitro>0,"simultaneous steer and boost")
	app.pointer(0,Vector2.ZERO,false)
	app.action("pause")
	verify(app.touches.is_empty(),"pause clears held controls")
	var before=app.heat.player.s
	app.action("custom")
	app.garage.set_paint("2040e2")
	app.garage.set_number("008")
	app.action("save")
	verify(app.state=="race" and app.heat.player.model.number=="008" and app.heat.player.s==before,"resume without changing race state")
	for i in range(app.garage.tracks.size()):
		verify(app.heat.road.spec.id==app.garage.tracks[i].id,"cup order")
		app.countdown=0
		while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
		verify(app.state=="finish","heat finish")
		app.set_state("result")
		verify(app.standings.size()==5,"all outcomes")
		if not app.tour_done:
			var restored=Garage.new()
			verify(int(restored.profile.cup.next)==i+1,"save between rounds")
			verify(int(restored.profile.cup.driver)==2 and restored.active().name=="MORNING RUN","driver retained")
			app.action("garage")
			verify(app.locked(),"no switching mid cup")
			app.action("lineup")
			app.action("pick1")
			verify(app.state=="lineup" and app.profile.driver==2,"lineup respects cup lock")
			app.back()
			app.back()
			app.action("go")
	verify(app.tour_done and app.profile.cup.is_empty(),"cup complete")
	app.action("quit")
	app.action("solo")
	app.action("go")
	app.countdown=0
	while app.state=="race" and app.heat.time<60:app.race_tick(1.0/60)
	verify(app.garage.ghost().size()>50 and app.record,"save ghost")
	app.start_heat()
	verify(app.ghost.size()>50,"load ghost")
	print("Custom car, 13-round championship, standings, upgrades, ghost and multi-touch checked.")

func test_weld_and_rival_bombs():
	var g=Garage.new(false)
	var p=g.profile
	p.hero="kit"
	p.cash=1200
	var stock=Heat.new(g.tracks[5],[g.player_entry(),g.cars[1]],[0,0,0],p,false,552)
	var cost=g.steel_price(3)
	verify(cost==240 and g.weld(3) and p.cash==1200-cost,"welder discount and purchase")
	verify(not g.weld(3) and not g.weld(-1) and not g.weld(4),"no charge for invalid kit or duplicate")
	var plate=g.plates("boat")
	var h=Heat.new(g.tracks[5],[g.player_entry(),g.rival_entry("sal")],[0,0,0],p,false,552)
	verify(h.player.mass>stock.player.mass and h.player.speed<stock.player.speed,"weight and top speed tradeoff")
	var rival=h.cars[1]
	var drop=h.drops[0]
	drop.pos=rival.p
	h.time=2.5
	h.tick_bombs(false)
	verify(rival.payload==1 and rival.fuse>0 and h.bombs==2 and drop.life<=0,"rival claimed only its own charge and warned")
	rival.fuse=0.01
	h.player.v=Vector2(200,0)
	h.tick_bombs(false)
	verify(rival.payload==0 and rival.stun==0 and h.rival_blasts==1 and h.steel_dirty,"AI fires and spends charge")
	verify(is_equal_approx(h.player.stun,0.36) and h.player.v.x>150 and plate.hp==82,"tugboat saves momentum and time")
	h.player.stun=0
	verify(not h.in_range(h.player,rival),"no chain stuns")
	h.player.grace=0
	h.player.v=Vector2(200,0)
	rival.payload=1
	rival.reload=0
	rival.fuse=0.01
	h.tick_bombs(false)
	verify(plate.hp==64 and h.player.stun>0.36,"wear reduces defense")
	verify(g.weld(3,true) and g.plates("boat").hp==85,"first patch")
	g.plates("boat").hp=42
	verify(g.weld(3,true) and g.plates("boat").hp==70,"second patch")
	g.plates("boat").hp=25
	verify(not g.weld(3,true),"no infinite repairs")
	for i in 2:Garage.Armor.hit(g.plates("boat"),1.0)
	g.save()
	verify(Garage.new().plates("boat").hp==0 and Garage.Armor.block(g.plates("boat"))==0,"broken steel persists")
	verify(g.weld(3) and g.plates("boat").hp==100,"replace worn steel")
	g.select_car(1)
	verify(g.plates("mule").kind==0,"armor stays on one car")
	g.select_car(0)
	verify(g.weld(0) and g.plates("boat").kind==0,"cut off for speed")
	var car=h.cars[1]
	car.stun=0
	car.payload=1
	car.reload=0
	car.fuse=0.1
	h.player.stun=0
	h.tick_bombs(true)
	verify(car.stun>0 and car.fuse==0 and car.payload==1,"interrupt an incoming blast")
	print("Steel, weight, speed, wear, two patches, replacement, rival pickup, fuse and counterplay checked.")

func test_callouts():
	var g=Garage.new(false)
	var p=g.profile
	var mk=preload("res://game/market.gd").new(g,71)
	p.hero="kit"
	p.cash=3000
	var r=g.rival("sal")
	r.cash=260
	var high=mk.challenge("sal",5,0,250,null,null)
	verify(mk.refusal(high)!="" and not mk.open_duel(high) and p.cash==3000,"decline without debit")
	var cash=mk.challenge("sal",5,0,50,null,null)
	verify(mk.open_duel(cash) and p.cash==2950 and r.cash==260,"single wager held")
	verify(not mk.open_duel(cash) and Garage.new().profile.cash==3000,"no duplicate and interrupted refund")
	mk.close_duel(true)
	verify(r.cash==210 and p.cash==3050 and mk.close_duel(true)=="","pay exactly once from rival")
	var mine=mk.new_part("e8",91,91)
	var theirs=mk.new_part("t1",63,63)
	p.shelf.append(mine)
	r.shelf.append(theirs)
	var parts=mk.challenge("sal",5,1,100,mine,theirs)
	verify(mk.open_duel(parts) and Garage.new().shelf_part(mine.uid)!=null,"parts untouched on interruption")
	mk.close_duel(true)
	verify(g.shelf_part(theirs.uid).cond==63 and g.shelf_part(mine.uid)!=null and not r.shelf.has(theirs),"exact prize part")
	verify(not mk.open_duel(parts),"stale wager rejected")
	r.shelf.append(mk.new_part("b1"))
	parts=mk.challenge("sal",5,1,0,mine,r.shelf[0])
	verify(mk.open_duel(parts),"revised part deal")
	mk.close_duel(false)
	verify(g.shelf_part(mine.uid)==null and mk.find(r.shelf,mine.uid).cond==91,"rival collects exact part")
	var pink=mk.challenge("sal",5,2,0,null,null)
	p.cup={"driver":0}
	verify(not mk.open_duel(pink),"protect circuit car")
	p.cup={}
	verify(mk.post({"kind":"car","id":"boat"},0) and not mk.open_duel(pink),"protect posted car")
	mk.pull(p.market.mine[0].uid)
	g.weld(2)
	g.buy(0)
	g.install(theirs.uid)
	verify(mk.open_duel(pink),"accept comparable pink slip")
	mk.close_duel(false)
	verify(not p.owned.has("boat") and r.car=="boat" and r.plate.kind==2 and r.levels[0]==1,"rival takes built car")
	g.select_car(g.index_of("wedge"))
	var back=mk.challenge("sal",5,2,0,null,null)
	verify(mk.open_duel(back),"win it back offer")
	mk.close_duel(true)
	verify(p.owned.has("boat") and g.ride("boat").parts.tires.uid==theirs.uid and g.plates("boat").kind==2 and g.tune_of("boat")[0]==1,"whole chassis returns")
	verify(mk.record("sal")==[3,2] and Garage.new().profile.records.sal==[3,2],"rival record persists")
	p.owned=["wedge"]
	verify(not mk.open_duel(mk.challenge("sal",5,2,0,null,null)),"protect last car")
	var a=mk.ads("car")[0]
	mk.watch(a)
	verify(mk.watched(a) and Garage.new().profile.watch.has(mk.watch_key(a)),"watch persists")
	mk.watch(a)
	verify(not mk.watched(a),"unwatch")
	for i in range(5,13):
		mk.tick([],i)
		var part=mk.LOCAL_PARTS[g.tracks[i].id]
		verify(mk.ads("part").any(func(x):return x.id==part),"local specialty "+part)
	print("Challenges, declines, exact stakes, refunds, valuable cars, watch list and all local parts checked.")

func test_five_car_bet():
	app.set_state("home")
	app.profile.hero="kit"
	app.profile.cash=700
	app.profile.track=12
	app.garage.rival("roux").cash=350
	app.action("race")
	app.action("quick")
	app.action("m_call:25")
	verify(app.dealer.circuit==12 and app.dealer.side_bet,"tap rival on grid")
	app.action("m_send")
	verify(app.state=="touchlist" and not app.dealer.offer.is_empty() and app.profile.cash==700,"review before payment")
	app.action("m_amount:25")
	verify(app.dealer.offer.is_empty(),"changing terms voids consent")
	app.action("m_send")
	app.action("m_send")
	var h=app.heat
	verify(app.state=="race" and h.cars.size()==5 and h.road.spec.id=="bayou" and app.profile.cash==625,"launch five-car challenge")
	verify(app.field_ids().count("roux")==1,"target present exactly once")
	var target=h.cars.filter(func(c):return c.model.racer=="roux")[0]
	var rest=h.cars.filter(func(c):return c.id!=0 and c!=target)
	h.results=[rest[0],app.heat.player,target,rest[1],rest[2]]
	h.rank=2
	h.best=12
	h.coins=100
	app.tally()
	verify(app.won_stake and app.profile.cash==875 and app.profile.duel.is_empty(),"second in field still wins side bet")
	app.set_state("events")
	app.action("m_call:25")
	app.action("m_pack")
	app.action("m_send")
	app.action("m_send")
	verify(app.heat.cars.size()==2,"switch back to heads up")
	app.action("pause")
	app.action("quit")
	verify(app.profile.cash==825 and app.dealer.market.record("roux")==[1,1],"forfeit and record")
	print("Five-car side bet, confirmation, relative finishing order and rematch checked.")

func test_heat_feel():
	app.profile.hero="dot"
	app.profile.help_seen=true
	app.profile.streak=4
	app.profile.best_streak=4
	app.mode=app.Quick
	app.start_heat()
	app.countdown=0
	var line=app.chase_line()
	verify(line.begins_with("HUNT") or line.begins_with("LEAD") or line=="CLEAR TRACK","chase line")
	app.heat.rank=1
	app.mark_streak()
	verify(app.profile.streak==5 and app.profile.best_streak==5,"streak climbs without touching cash")
	app.heat.rank=4
	app.mark_streak()
	verify(app.profile.streak==0 and app.broke_from==5,"streak snaps")
	app.heat.time=1.0
	app.note_chain()
	app.note_chain()
	app.note_chain()
	verify(app.chain==3 and app.chain_peak==3,"chain builds in one scramble")
	print("Chase line, win streak and chain checked.")

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	test_driving()
	test_contact()
	test_bodies()
	test_liveries()
	test_bombs()
	test_garage()
	test_parts()
	test_market()
	test_cast()
	test_duels()
	test_old_save()
	app.profile.bombs=99
	app.action("pick2")
	app.profile.garage.suit.enabled=true
	app.garage.select_car(2)
	app.profile.help_seen=false
	test_flow()
	test_five_car_bet()
	test_weld_and_rival_bombs()
	test_callouts()
	test_heat_feel()
	print("Failures ",failures)
	app.queue_free()
	await process_frame
	quit(failures)
