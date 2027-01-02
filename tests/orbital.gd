extends SceneTree
# Short checks for gameplay, save migration, loaners, and the market.
const Heat=preload("res://game/heat.gd")
const Garage=preload("res://game/garage.gd")
const Market=preload("res://game/market.gd")
var app
var failures=0

func check(ok,what):
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func _initialize():
	if OS.get_environment("BEATERS_TEST_PROFILE")!="isolated" or not OS.get_cmdline_user_args().has("--smoke"):
		printerr("Use tests/verify.sh for an isolated test profile.")
		quit(2)
		return
	call_deferred("run")

func test_lock(g):
	var h=Heat.new(g.tracks[2],g.cars,[0,0,0],g.profile,false,7)
	h.missiles=2
	var c=h.cars[3]
	c.s=h.road.length+10
	c.p=Vector2(95,250)
	h.cars[1].s=500
	check(h.leader_id()==3 and h.target_count()>0,"lock uses cumulative laps, not proximity")
	c.grace=0.6
	h.tick_missile(true)
	check(h.missiles==2 and h.lock_id<0,"protected leader cannot be targeted")
	c.grace=0
	h.tick_missile(true)
	check(h.lock_id==3 and h.missiles==1,"one charge debited")
	h.cars[1].s=c.s+50
	for i in h.FLIGHT_TICKS-1:
		c.p+=Vector2(4,1)
		h.tick_missile(true)
	check(h.missiles==1 and h.lock_id==3 and c.stun==0,"lock follows the original leader through a pass")
	c.nitro=0.4
	c.fuse=0.5
	c.v=Vector2(200,0)
	h.tick_missile(false)
	check(h.struck and h.lock_id<0 and c.stun==h.STUN_TIME and c.fuse==0 and c.v.x<70 and c.nitro==0,"normal blast stop")
	check(h.events.back()[1]==c.p and h.cars[1].stun==0 and h.player.stun==0,"impact follows only the selected roof")
	h.tick_missile(true)
	check(h.missiles==1 and h.lock_id<0,"one hit per race")
	c.grace=0
	c.stun=0
	h=Heat.new(g.tracks[0],g.cars,[0,0,0],g.profile)
	h.missiles=1
	h.player.s=555
	h.tick_missile(true)
	check(h.missiles==1 and h.lock_id<0,"leader never targets self")
	h.player.s=-121
	h.tick_missile(true)
	h.cars[h.lock_id].finish=1
	h.tick_missile(false)
	check(h.missiles==1 and h.lock_id<0 and not h.struck,"finish refunds lost lock")
	h.cars[1].finish=-1
	h.tick_missile(true)
	h.cars[h.lock_id].grace=1.4
	h.tick_missile(false)
	check(h.missiles==1 and h.lock_id<0,"no chain stun after another blast")
	h.cars[1].grace=0
	h.cars[1].plate=Garage.Armor.fresh(3)
	h.tick_missile(true)
	for i in h.FLIGHT_TICKS:h.tick_missile(false)
	check(h.steel_dirty and h.cars[1].plate.hp==82 and is_equal_approx(h.cars[1].stun,0.36),"steel blocks satellite impact")
	var solo=Heat.new(g.tracks[0],g.cars,[0,0,0],g.profile,true)
	solo.tick([0.0,false,false,1.0],true,true)
	check(solo.lock_id<0 and solo.drops.is_empty(),"no weapons on a solo lap")

func test_parts(g):
	var m=app.dealer.market
	var p=g.profile
	check(g.cars.size()==24 and g.parts.size()==57,"24 cars and 57 parts")
	var specs=JSON.parse_string(FileAccess.get_file_as_string("res://data/paint.json"))
	var ids={}
	var numbers={}
	for c in g.cars:
		check(not ids.has(c.id) and not numbers.has(c.number),"unique car and number "+c.id)
		ids[c.id]=true
		numbers[c.number]=true
		var spec=specs[c.id]
		var path=PackedVector2Array()
		for j in range(0,spec.shell.size(),2):path.append(Vector2(spec.shell[j],spec.shell[j+1]))
		check(not Geometry2D.triangulate_polygon(path).is_empty(),"paint shell "+c.id)
		check(c.portrait!=null and c.sprite!=null and spec.door.size()==6 and spec.roof.size()==4,"art "+c.id)
	for i in g.tracks.size():
		m.stock(i)
		var part=m.LOCAL_PARTS[g.tracks[i].id]
		check(m.ads("part").any(func(a):return a.id==part and a.town==i),"local listing "+part)
	for id in g.parts:
		var a=m.new_part(id,85,85)
		var slot=g.parts[id].slot
		p.shelf.append(a)
		check(g.install(a.uid) and g.ride(g.base().id).parts[slot].id==id,"mount "+id)
		g.mods()
		check(g.uninstall(slot),"remove "+id)
		p.shelf.clear()
	p.cash=1400
	var original=m.new_part("e1",91,91)
	p.shelf.append(original)
	g.install(original.uid)
	var ad=m.part_ad("e9",0)
	p.market.ads.append(ad)
	var quote=m.fit_quote(ad)
	check(quote.credit>0,"positive trade credit")
	var price=quote.cost
	ad.price+=10
	check(not m.buy_fitted(ad,quote) and p.cash==1400,"changed deal rejected")
	ad.price-=10
	for i in g.SHELF_LIMIT:p.shelf.append(m.new_part("t2"))
	check(m.buy_fitted(ad,quote) and p.cash==1400-price and p.shelf.size()==g.SHELF_LIMIT,"fit with full shelf")
	check(not m.buy_fitted(ad,quote) and m.buy(ad)=="" and g.ride("boat").parts.engine.uid==ad.uid,"no duplicate sale")
	check(Garage.new().ride("boat").parts.engine.uid==ad.uid,"fitted purchase persists")
	p.shelf.clear()
	var spare=m.new_part("g7",90,90)
	p.shelf.append(spare)
	var bid=m.best_buyer(m.my_items()[0])
	var initial=p.cash
	var mine=m.my_items()[0]
	check(m.propose(bid.who,mine,null,-bid.price)==1 and p.cash==initial+bid.price,"cash offer settles")
	check(m.propose(bid.who,null,mine,bid.price)!=1,"no instant profitable buyback")
	var posted={"kind":"car","id":"boat"}
	check(m.post(posted,2),"list fitted car")
	g.uninstall("engine")
	var new_ask=m.ask(posted,2)
	var before=p.cash
	m.sell_mine()
	check(p.cash<=before+new_ask and (p.market.mine.is_empty() or p.market.mine[0].price<=new_ask),"pulling parts lowers old asking price")
	if not p.market.mine.is_empty():m.pull(p.market.mine[0].uid)
	print("Garage, art, all fitted parts, local inventory, trade credit and resale tested.")

func test_inputs(g):
	var p=g.profile
	p.cash=220
	p.hero="dot"
	p.help_seen=true
	app.action("garage")
	app.action("bomb_shop")
	app.action("missile_order")
	app.action("missile_order")
	check(p.missiles==3 and p.cash==0 and not g.buy_missile(),"bounded rack")
	app.back()
	app.back()
	app.drive_seed=172
	app.start_heat(true)
	app.controls=[[Rect2(10,600,120,100),"left"],[Rect2(540,600,130,110),"launch"]]
	app.pointer(0,app.to_global(Vector2(550,621)),true)
	check(not app.launch,"no countdown input")
	app.countdown=0
	app.pointer(1,app.to_global(Vector2(55,621)),true)
	app.pointer(0,app.to_global(Vector2(550,621)),true,true)
	check(not app.launch,"sliding over the button does not spend a charge")
	app.pointer(0,app.to_global(Vector2(550,621)),true)
	app.race_tick(1.0/60)
	check(app.held("left") and app.heat.lock_id>0 and Garage.new().profile.missiles==2,"steering and saved launch")
	app.action("pause")
	var frozen=app.heat.flight
	app.advance(1)
	check(app.heat.flight==frozen,"pause freezes flight")
	app.action("resume")
	for i in app.heat.FLIGHT_TICKS:app.race_tick(1.0/60)
	check(app.heat.struck and app.field.impact>0,"visible impact on a moving target")
	app.action("pause")
	app.action("quit")
	app.action("m_open")
	app.action("m_catalog")
	check(app.state=="catalog" and app.dealer.catalog().size()==24,"catalog")
	app.action("m_focus:8")
	app.action("m_pin")
	check(p.watch.has("car.tinlizzie"),"watch directly from catalog")
	var previous=app.heat
	var snapshot=JSON.stringify(p)
	app.action("m_preview")
	check(app.heat.solo and app.heat.player.model.id=="tinlizzie","free test drive")
	app.countdown=0
	for i in 3000:
		app.race_tick(1.0/60)
		if app.state=="finish":break
	check(app.state=="finish","test lap finishes")
	app.advance(2.0)
	check(app.state=="catalog" and app.heat==previous and snapshot==JSON.stringify(p),"test lap never changes garage, prior race or progression")
	app.action("m_preview")
	app.action("pause")
	app.action("quit")
	check(app.state=="catalog" and app.demo.is_empty(),"return the keys early")
	var count=0
	for i in 6:
		app.action("m_section:%d"%i)
		count+=app.dealer.catalog().size()
	check(count==57,"every part in guide")
	app.back()
	check(app.state=="touchlist","test preserves navigation")
	app.action("m_tab:2")
	app.action("m_pick:0")
	app.action("m_buyer")
	check(app.dealer.tab=="trade" and app.dealer.cash<0 and app.dealer.my_side()!=null and app.dealer.their_side()==null,"prefill cash sale for approval")
	print("Missile touch input, persistence, animation, catalog, test drive and buyer search checked.")

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	var g=app.garage
	test_lock(g)
	test_parts(g)
	test_inputs(g)
	print("Orbital failures ",failures)
	app.queue_free()
	await process_frame
	quit(failures)
