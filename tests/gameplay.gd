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
	app.profile.cash=999
	for i in 3:verify(app.garage.buy(0),"buy")
	verify(not app.garage.buy(0) and app.profile.cash==324,"limit and price")

func test_flow():
	app.action("race")
	app.action("cup")
	app.action("go")
	verify(app.state=="help","first race instructions")
	app.action("helpdone")
	app.countdown=0
	app.controls=[[Rect2(10,600,120,100),"left"],[Rect2(1000,600,160,100),"nitro"]]
	app.pointer(0,app.to_global(Vector2(60,630)),true)
	app.pointer(1,app.to_global(Vector2(1080,630)),true)
	app.race_tick(1.0/60)
	verify(app.held("left") and app.heat.player.nitro>0,"simultaneous steer and boost")
	app.pointer(0,Vector2.ZERO,false)
	app.action("pause")
	verify(app.touches.is_empty(),"pause clears held controls")
	app.action("resume")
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
	print("Custom car, 5-round championship, standings, upgrades, ghost and multi-touch checked.")

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	test_driving()
	test_contact()
	test_garage()
	test_flow()
	print("Failures ",failures)
	app.queue_free()
	await process_frame
	quit(failures)
