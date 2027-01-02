extends Node2D

const Garage = preload("res://game/garage.gd")
const Heat = preload("res://game/heat.gd")
const Arena = preload("res://game/arena.gd")
const Field = preload("res://game/field.gd")
const Audio = preload("res://game/sound.gd")
const UI = preload("res://game/market_view.gd")
const Dealer = preload("res://game/dealer.gd")
const Quick=0
const Cup=1
const Solo=2
const Duel=3
var garage
var dealer
var duel = {}
var verdict = ""
var won_stake=false
var chain := 0
var chain_peak := 0
var chain_until := 0.0
var close_cool := 0.0
var broke_from := 0
var profile
var heat
var demo={}
var ghost = []
var standings = []
var champ = false
var bounty = false
var hole_shot = false
var garage_page = 0
var lamps_on = false
var lamp_lift = 0.0
var record = false
var tour_done = false
var mode = Quick
var state = "home"
var return_to = "home"
var options_from = "home"
var ui
var arena
var scenery: SubViewport
var scenery_image: Sprite2D
const ART_SCALE = 1.6
const ART_OFFSET = Vector2(280,20)
var field
var world
var sound
var screen_w = 1280.0
var margin = 48.0
var frame = 0.0
var clock = 0.0
var countdown = 0.0
var finish_time = 0.0
var toast = ""
var timer = 0.0
var shock = 0.0
var camera_scale = 1.0
var touches = {}
var fire = false
var name_input
var number_input
var paint_shop
var editing_heat = false
var detonate = false
var launch = false
var order = 1
var dialog
var controls = []
var pressed = {}
var last_ui = 0
var drive_seed = 0
var testing = false

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	testing = OS.get_cmdline_user_args().has("--smoke")
	garage = Garage.new(not testing)
	profile = garage.profile
	if DisplayServer.get_name()!="headless":
		paint_shop=preload("res://game/paint_shop.gd").new()
		add_child(paint_shop)
		paint_shop.ready_to_race.connect(func():
			if field and heat:field.queue_redraw())
	audio_setup()
	dealer = Dealer.new(self,20261 if testing else 0)
	world = Node2D.new()
	add_child(world)
	# One offscreen pass per heat. Reuse a single texture for the clay, barriers,
	# crowd and landscape even while the camera follows a moving car.
	scenery = SubViewport.new()
	scenery.size = Vector2i(2944,1216)
	scenery.disable_3d = true
	scenery.gui_disable_input = true
	scenery.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(scenery)
	arena = Arena.new()
	arena.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arena.position = ART_OFFSET * ART_SCALE
	arena.scale = Vector2.ONE * ART_SCALE
	scenery.add_child(arena)
	scenery_image = Sprite2D.new()
	scenery_image.centered = false
	scenery_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	scenery_image.texture = scenery.get_texture()
	scenery_image.position = -ART_OFFSET
	scenery_image.scale = Vector2.ONE / ART_SCALE
	world.add_child(scenery_image)
	field = Field.new()
	world.add_child(field)
	world.hide()
	ui = UI.new()
	ui.g = self
	add_child(ui)
	get_viewport().size_changed.connect(layout)
	layout()
	set_state("home")

func audio_setup():
	sound = Audio.new()
	add_child(sound)
	sound.enabled = profile.audio
	sound.music_on = profile.music

func layout():
	var size = get_viewport_rect().size
	var factor = minf(size.y/720.0,size.x/1280.0)
	scale = Vector2.ONE*factor
	screen_w = minf(size.x/factor,1800)
	position = (size - Vector2(screen_w,720)*factor)*0.5
	margin = 50.0
	if OS.has_feature("mobile"):
		var safe = DisplayServer.get_display_safe_area()
		var pixels = DisplayServer.screen_get_size()
		if safe.has_area() and pixels.x>0:
			margin = clampf(maxf(safe.position.x,pixels.x-safe.end.x)*screen_w/pixels.x+10.0,50,120)
	if name_input: move_name()
	ui.queue_redraw()

func set_state(next):
	if next in ["home","events","race"] and demo.is_empty():dealer.trail.clear()
	if next in ["home","events"] and mode==Duel:mode=Quick
	state = next
	garage_page=clampi(garage_page,0,maxi(0,ceili(garage.owned_cars().size()/5.0)-1))
	controls.clear()
	pressed.clear()
	touches.clear()
	frame = 0
	fire=false
	detonate=false
	launch=false
	timer = 0
	world.visible = state in ["race","pause","finish","help","abandon"] or (state=="options" and options_from=="pause")
	if state!="custom" and name_input:
		number_input.queue_free()
		number_input=null
		name_input.queue_free()
		name_input=null
	ui.queue_redraw()

func show_message(s,t:=1.35):
	toast = s
	timer = t

func buzz(ms):
	if profile.buzz and OS.has_feature("mobile"):Input.vibrate_handheld(ms)

func track():
	if mode==Cup:
		return garage.tracks[int(profile.cup.get("next",0))]
	if mode==Duel:return garage.tracks[int(duel.track)]
	return garage.tracks[profile.track]

func field_ids():
	if mode==Duel:
		if not duel.get("pack",false):return [duel.who]
		var field_ids_=garage.pick_field(int(duel.track),profile.starts)
		if not field_ids_.has(duel.who):field_ids_[3]=duel.who
		return field_ids_
	if mode==Cup:
		return profile.cup.field if profile.cup.has("field") else garage.pick_field(0,profile.starts)
	return garage.pick_field(profile.track,profile.starts)

func lineup():
	var entries = [garage.player_entry()]
	for id in field_ids():entries.append(garage.rival_entry(id))
	return entries

func start_duel(m):
	if not dealer.market.open_duel(m):
		show_message("THAT DEAL IS OFF")
		return
	duel=m.duplicate()
	mode = Duel
	profile.help_seen=true
	start_heat()

# A loaner uses a fresh solo simulation. The owned garage, tour, prior
# result, ghost records, inventory and Touchlist night are left untouched.
func test_drive(index):
	if demo.is_empty():
		demo={"index":index,"from":state,"prior":heat,"peak":chain_peak,"chain":chain,"until":chain_until}
	var model=garage.cars[index].duplicate()
	model.driver="YOU"
	model.racer="you"
	heat=Heat.new(garage.tracks[profile.track],[model],[0,0,0],profile,true)
	arena.setup(heat.road)
	scenery.render_target_update_mode=SubViewport.UPDATE_ONCE
	field.setup(self)
	field.ghost=[]
	field.queue_redraw()
	camera_scale=1.0
	countdown=3.0
	hole_shot=false
	chain=0
	chain_peak=0
	chain_until=0.0
	shock=0.0
	set_state("race")
	camera(0.0)
	sound.play("beep")

func end_demo():
	var text="TEST LAP   /   %.2f s"%heat.time if heat.complete else "RETURNED THE KEYS"
	heat=demo.prior
	chain_peak=demo.peak
	chain=demo.chain
	chain_until=demo.until
	set_state(demo.from)
	demo={}
	show_message(text,1.9)

func start_heat(retry=false):
	if mode==Cup and profile.cup.is_empty():
		profile.cup={"length":garage.tracks.size(),"next":0,"driver":profile.driver,"custom":profile.custom,"points":{},"wins":{},"field":garage.pick_field(0,profile.starts)}
		garage.save()
	if mode==Cup:
		profile.driver = int(profile.cup.driver)
		profile.custom = profile.cup.custom
		if profile.custom: garage.load_custom()
	if not retry: drive_seed = randi()
	heat = Heat.new(track(),lineup(),garage.tune(),profile,mode==Solo,drive_seed)
	arena.setup(heat.road)
	scenery.render_target_update_mode = SubViewport.UPDATE_ONCE
	ghost = garage.ghost() if mode==Solo else []
	field.setup(self)
	field.queue_redraw()
	shock=0.0
	camera_scale=1.0
	countdown = 3.0
	finish_time = 0
	tour_done=false
	bounty=false
	hole_shot=false
	record=false
	champ=false
	verdict=""
	chain=0
	chain_peak=0
	chain_until=0.0
	close_cool=0.0
	broke_from=0
	set_state("race" if profile.help_seen else "help")
	if state=="race":sound.play("beep")
	camera(0.0)

func mark_streak():
	broke_from=0
	if heat.solo:
		return
	if heat.rank==1:
		profile.streak=int(profile.streak)+1
		profile.best_streak=maxi(int(profile.best_streak),int(profile.streak))
	else:
		broke_from=int(profile.streak)
		profile.streak=0

func tally():
	var driver = heat.player.model
	var t = heat.road.spec
	mark_streak()
	heat.coins=roundi(heat.coins*garage.perk("purse",1.0))
	if bounty:
		profile.bounties[t.id]=true
		heat.coins+=Heat.BOUNTY
	profile.cash += heat.coins
	profile.hits += heat.player.hits
	if mode==Solo:
		var key = garage.ghost_key()
		record = heat.time<profile.best.get(key,INF)
		if record and garage.save_ghost(heat):
			if not profile.best.has(key):
				heat.coins=12
				profile.cash+=heat.coins
			profile.best[key]=heat.time
	else:
		profile.starts += 1
		if heat.rank==1: profile.wins += 1
		var key = "lap_"+t.id
		record = heat.best<profile.best.get(key,INF)
		if record: profile.best[key]=heat.best
	if mode==Cup:
		var tour = profile.cup
		tour.next += 1
		standings.clear()
		for i in heat.results.size():
			var c = heat.results[i].model
			tour.points[c.racer]=int(tour.points.get(c.racer,0))+Heat.POINTS[i]
			tour.wins[c.racer]=int(tour.wins.get(c.racer,0))+int(i==0)
			standings.append({"car":c,"points":tour.points[c.racer],"wins":tour.wins[c.racer],"place":i})
		standings.sort_custom(func(a,b):
			if a.points!=b.points:return a.points>b.points
			if a.wins!=b.wins:return a.wins>b.wins
			return a.place<b.place)
		tour_done = tour.next>=garage.tour_length()
		if tour_done:
			champ = standings[0].car.racer==driver.racer
			if champ:
				profile.trophies+=1
				profile.cash+=Heat.CUP_PRIZE
			profile.cup={}
	if mode!=Solo:
		# Apply wear to the actual race car before it can change hands.
		dealer.market.wear()
		var order_ids=heat.results.map(func(c):return c.model.racer)
		if mode==Duel:
			won_stake=order_ids.find("you")<order_ids.find(duel.who)
			verdict=dealer.market.close_duel(won_stake)
		if garage.perk("bomb"):profile.bombs=mini(garage.BOMB_LIMIT,profile.bombs+1)
		dealer.market.tick(order_ids,garage.tracks.find(t))
	garage.save()
	set_state("finish")
	sound.play("finish",-8.0,1.2 if heat.rank==1 else 0.86)
	buzz(85)

func race_effects():
	for e in heat.events:
		if e[0] in ["slam","land","wall","can"]:field.burst(e[1],e[0])
		if e[0]=="bomb":
			field.burst(e[1],"bomb")
			if not e[2]:continue
			show_message("BOMB PICKUP   +1",0.85)
			sound.play("pickup",-7.0,0.78)
			buzz(16)
		elif e[0]=="launch":
			show_message("LOCK   /   "+heat.cars[e[3]].model.driver,1.15)
			sound.play("uplink",-6.0)
			buzz(22)
		elif e[0]=="strike":
			field.burst(e[1],"strike")
			sound.play("blast",-3.0,0.78)
			buzz(80)
			shock=0.20
			note_chain()
			show_message("DIRECT HIT   /   "+heat.cars[e[3]].model.driver,1.25)
		elif e[0]=="fuse":
			if e[2]:
				sound.play("beep",-7.0,0.72)
				buzz(14)
		elif e[0]=="blast":
			field.burst(e[1],"blast")
			sound.play("blast",-4.0 if e[2] or e[5] else -15.0)
			if e[2] or e[5]:
				buzz(68)
				shock=0.15
			if e[2]:show_message("STALLED   ×%d"%e[3],1.0)
			elif e[5]:
				var who=heat.cars[e[4]].model.driver
				var plate=heat.player.plate
				var text="GOT YOU" if not plate.kind else "STEEL %d%%"%plate.hp if plate.hp>0 else "STEEL GONE!"
				show_message(who+"  /  "+text,1.45)
		elif e[0]=="miss":
			show_message(e[3],0.8)
		elif e[0]=="rescue":
			show_message("BACK IN IT!",0.8)
		elif e[0]=="lap":
			if not heat.complete:show_message("FINAL LAP!" if heat.player.lap==heat.laps-1 else "LAP 2   /   %.2f s" % e[2])
			sound.play("pickup",-10.0,1.3)
		elif e[2]:
			match e[0]:
				"slam":
					sound.play("hit",-4.0,randf_range(0.74,1.23))
					shock = 0.18
					buzz(42)
					if timer<=0:
						var rival=garage.person(heat.cars[e[4]].model.get("racer",""))
						if not rival.is_empty() and randf()<0.6:show_message(rival.short+": "+rival.hits[randi()%rival.hits.size()],1.05)
						else:show_message(["PAINT SWAP!","THAT'LL BUFF OUT","FENDER BENDER!","HOLD MY TEA!"][heat.player.hits%4],0.65)
					note_chain()
				"wall":
					shock=0.09
					sound.play("thump")
					buzz(22)
				"land":
					sound.play("thump",-8.0,0.88)
					buzz(23)
					note_chain()
				"boost":
					sound.play("boost",-6.0)
					buzz(26)
					note_chain()
				"can":
					sound.play("pickup")
					note_chain()
		elif e[0]=="slam" and e[1].distance_to(heat.player.p)<300:
			sound.play("hit",-18.0,0.85)

func note_chain():
	if heat.time<=chain_until:
		chain+=1
	else:
		chain=1
	chain_until=heat.time+2.6
	chain_peak=maxi(chain_peak,chain)
	if chain>=3:
		show_message("CHAIN  ×%d"%chain,0.72)
		sound.play("chain",-9.0,0.9+minf(chain,6)*0.04)
		shock=maxf(shock,0.07)

func flavor(was_rank):
	if heat.complete or close_cool>0.0 or heat.solo:
		return
	if heat.rank<was_rank and heat.time>0.8:
		var victim=""
		var best=-1.0e9
		for c in heat.cars:
			if c.id==0:
				continue
			var gap=c.s-heat.player.s
			if gap<0.0 and gap>best:
				best=gap
				victim=c.model.driver if c.model.get("driver","")!="" else "#"+str(c.model.number)
		show_message("PASSED  "+victim if victim!="" else "PASSED!",0.7)
		sound.play("pass",-8.0,1.08)
		close_cool=0.9
		return
	if heat.player.v.length()<110 or heat.player.air>0:
		return
	for c in heat.cars:
		if c.id==0 or c.finish>=0 or c.air>0 or c.stun>0:
			continue
		var d=heat.player.p.distance_to(c.p)
		if d<58 and d>26 and absf(heat.road.loop_delta(heat.player.s,c.s))<48:
			var name=c.model.driver if c.model.get("driver","")!="" else "#"+str(c.model.number)
			show_message("INCHES OFF  "+name,0.55)
			sound.play("pass",-14.0,1.32)
			close_cool=1.35
			return

func chase_line():
	if not heat or heat.solo or countdown>0:
		return ""
	var ahead=null
	var ahead_d=1.0e9
	var back=null
	var back_d=1.0e9
	for c in heat.cars:
		if c.id==0:
			continue
		var gap=c.s-heat.player.s
		if gap>6.0 and gap<ahead_d:
			ahead_d=gap
			ahead=c
		elif gap<-6.0 and -gap<back_d:
			back_d=-gap
			back=c
	if ahead:
		var who=ahead.model.driver if ahead.model.get("driver","")!="" else "#"+str(ahead.model.number)
		return "HUNT  %s    %d YD"%[who,int(ahead_d)]
	if back:
		var who=back.model.driver if back.model.get("driver","")!="" else "#"+str(back.model.number)
		return "LEAD  %s    %d YD"%[who,int(back_d)]
	return "CLEAR TRACK"

func _physics_process(dt):
	if state!="race" or testing: return
	race_tick(dt)

func race_tick(dt):
	if countdown>0:
		if fire:
			hole_shot = countdown<=0.34
			fire=false
		var was = ceili(countdown)
		countdown=maxf(0,countdown-dt)
		if heat.road.spec.get("night",false) and countdown>=2.0: field.queue_redraw()
		if ceili(countdown)<was:
			sound.play("start" if countdown<=0 else "beep")
			if countdown<=0 and hole_shot:
				heat.reward(heat.player,1.0)
				fire=true
				show_message("HOLESHOT!   FREE BOOST",1.1)
		return
	var steer = float(held("right"))-float(held("left"))
	var drift = held("drift")
	var was_rank=heat.rank
	var quiet=timer
	heat.tick([steer,drift,fire,1.0],detonate,launch)
	detonate=false
	launch=false
	if not heat.solo and (heat.bombs!=profile.bombs or heat.missiles!=profile.missiles or heat.steel_dirty):
		profile.bombs=heat.bombs
		profile.missiles=heat.missiles
		garage.save()
	fire = false
	race_effects()
	if timer==quiet:
		flavor(was_rank)
	close_cool=maxf(0.0,close_cool-dt)
	var t=heat.road.spec
	if not heat.solo and not bounty and not profile.bounties.has(t.id) and t.has("metric"):
		if heat.player.get(t.metric,0)>=t.goal:
			bounty=true
			sound.play("buy",-6.0)
			show_message("BOUNTY!   +$%d"%Heat.BOUNTY,1.65)
	field.step(dt)
	if heat.complete:
		if demo.is_empty():tally()
		else:
			set_state("finish")
			sound.play("finish")

func held(key):
	if touches.values().has(key): return true
	match key:
		"right":return Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
		"left":return Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
		"drift":return Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	return false

func camera(dt):
	if not heat: return
	var goal = 1.0
	if profile.zoom: goal=1.62
	if countdown>0.0 and not profile.zoom:goal+=clampf((countdown-1.0)*0.30,0,0.6)
	if state=="help":goal=1.0
	camera_scale=lerpf(camera_scale,goal,minf(1,dt*9.0))
	var z = camera_scale
	var center = Vector2(640,360)
	var focus = heat.player.p+heat.player.v*0.19
	var target = center.lerp(focus,clampf((z-1.0)*2.0,0,1))
	var half = Vector2(screen_w/2,360)
	var p = half-target*z
	p.x = clampf(p.x,half.x+590-1230*z,half.x-590-50*z)
	p.y = clampf(p.y,604-603*z,82-86*z)
	if shock>0:p+=Vector2(sin(clock*160),cos(clock*137))*shock*25
	world.position = p
	world.scale = Vector2.ONE*z

func _process(dt):
	if testing: return
	advance(dt)

func advance(dt):
	if paint_shop:
		if state=="custom":
			paint_shop.render(garage.custom_car)
		else:
			for car in garage.built.values()+garage.rival_cars.values():
				if not car.get("baked",false):
					paint_shop.render(car)
					break
	clock+=dt
	frame+=dt
	if state=="lineup":
		lamp_lift=move_toward(lamp_lift,1.0 if lamps_on else 0.0,dt*3.2)
	timer=maxf(0,timer-dt)
	shock=maxf(0,shock-dt)
	if world.visible and state!="pause": camera(dt)
	if state=="finish" and frame>1.6:
		if demo.is_empty():set_state("result")
		else:end_demo()
	sound.mix(heat.player if heat else null,state=="race",not world.visible,dt)
	ui.queue_redraw()

func open_garage():
	if mode==Cup and not profile.cup.is_empty() and state in ["events","result"]:
		profile.driver=int(profile.cup.driver)
		profile.custom=profile.cup.custom
		if profile.custom:garage.load_custom()
	garage_page=maxi(0,garage.owned_cars().find(profile.driver))/5
	return_to=state
	set_state("garage")

func locked():
	return mode==Cup and not profile.cup.is_empty() and (state=="events" or return_to in ["events","result"])

func open_custom():
	editing_heat=state=="pause"
	garage.edit(editing_heat and not profile.custom)
	set_state("custom")
	name_input=LineEdit.new()
	name_input.max_length=15
	name_input.text=garage.draft.name
	name_input.placeholder_text="NAME YOUR CAR"
	name_input.alignment=HORIZONTAL_ALIGNMENT_CENTER
	name_input.add_theme_font_override("font",ui.Head)
	name_input.add_theme_font_size_override("font_size",32)
	name_input.add_theme_color_override("font_color",ui.PAPER)
	name_input.text_submitted.connect(func(_value):name_input.release_focus())
	add_child(name_input)
	number_input=LineEdit.new()
	number_input.max_length=3
	number_input.text=garage.draft.number
	number_input.placeholder_text=garage.base().number
	number_input.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	number_input.alignment=HORIZONTAL_ALIGNMENT_CENTER
	number_input.add_theme_font_override("font",ui.Big)
	number_input.add_theme_font_size_override("font_size",45)
	number_input.add_theme_color_override("font_color",ui.GOLD)
	number_input.select_all_on_focus=true
	number_input.text_changed.connect(func(code):
		var clean=garage.set_number(code)
		if clean!=code:
			number_input.text=clean
			number_input.caret_column=clean.length())
	number_input.text_submitted.connect(func(_value):number_input.release_focus())
	add_child(number_input)
	move_name()

func move_name():
	var x=maxf(screen_w*0.5-54,margin+520)
	var right=screen_w-margin-30
	name_input.position=Vector2(x,162)
	name_input.size=Vector2(right-x-263,64)
	number_input.position=Vector2(right-171,162)
	number_input.size=Vector2(102,64)

func browse():
	if name_input:name_input.release_focus()
	if number_input:number_input.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE) and not testing:
		var res = DisplayServer.file_dialog_show("Choose your car","","",false,DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,PackedStringArray(["*.jpg,*.png,*.jpeg,*.webp;Car photos;image/jpeg,image/png,image/webp"]),picked)
		if res==OK:return
	dialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_USERDATA if OS.has_feature("ios") else FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.jpg,*.png,*.jpeg,*.webp;Car photos"])
	add_child(dialog)
	dialog.file_selected.connect(func(path):picked(true,[path],0))
	dialog.canceled.connect(func():dialog.queue_free())
	dialog.popup_centered_ratio(0.85)

func picked(ok,files,_filter):
	if is_instance_valid(dialog):dialog.queue_free()
	if ok and files.size() and state=="custom":
		if garage.import_picture(files[0]):show_message("PHOTO LOADED",1.0)
		else:show_message("USE A PNG, JPG OR WEBP UNDER 24 MB",2.8)

func action(key):
	if key.is_empty():return
	if state!="race":sound.play("tap",-12.0)
	if dealer.act(key):return
	if key.begins_with("pick"):
		if locked():return
		var index = int(key.substr(4))
		if not garage.owns(index):return
		if index!=profile.driver:
			garage.select_car(index)
			garage.save()
		if state=="lineup":set_state("garage")
		return
	if key.begins_with("color"):
		garage.set_paint(garage.palette[int(key.substr(5))])
		return
	if key.begins_with("buy"):
		var i=int(key.substr(3))
		if garage.buy(i):
			buzz(20)
			sound.play("buy")
			show_message("BOLTED ON!",0.9)
		else:show_message("EARN CASH IN A HEAT",1.25)
		return
	match key:
		"stripe":
			garage.draft.stripe=(int(garage.draft.stripe)+1)%4
			garage.refresh()
		"accent":
			var colors=["fff1ce","091821","ffca34","ff472d","4de2d1","ef56be","a785fa"]
			garage.draft.accent=colors[(colors.find(garage.draft.accent)+1)%colors.size()]
			if not garage.draft.stripe:garage.draft.stripe=1
			garage.refresh()
		"number_up","number_down":
			var code=garage.draft.number
			var n=posmod(int(code)+(1 if key=="number_up" else -1),1000)
			number_input.text=str(n).pad_zeros(code.length() if code.begins_with("0") else 1)
			garage.set_number(number_input.text)
		"bomb_shop":
			order=mini(1,garage.bomb_capacity())
			set_state("bomb_shop")
		"missile_order":
			if garage.buy_missile():
				order=mini(order,garage.bomb_capacity())
				sound.play("buy")
				buzz(22)
				show_message("SATELLITE LINKED   /   %d IN STOCK"%profile.missiles)
			else:
				show_message("MISSILE RACK FULL" if profile.missiles>=garage.MISSILE_LIMIT else "NEED $%d FOR A MISSILE"%garage.MISSILE_PRICE)
		"less","plus","five","max":
			var n=garage.bomb_capacity()
			if n>0:
				order=clampi(n if key=="max" else order+{"less":-1,"plus":1,"five":5}[key],1,n)
		"purchase":
			if garage.buy_bombs(order):
				set_state("garage")
				sound.play("buy")
				buzz(22)
				show_message("%d BOMBS LOADED"%profile.bombs,1.0)
			else:
				show_message("BOMB RACK FULL" if profile.bombs==garage.BOMB_LIMIT else "EARN CASH IN A RACE")
		"back","back_select": back()
		"race":
			mode=Cup if not profile.cup.is_empty() else Quick
			if profile.hero=="":dealer.open_cast("events")
			else:set_state("events")
		"quick","cup","solo":
			mode=["quick","cup","solo"].find(key)
			if mode==Cup and not profile.cup.is_empty():
				profile.driver=int(profile.cup.driver)
				profile.custom=profile.cup.custom
				if profile.custom:garage.load_custom()
		"prev","next":
			profile.track=posmod(profile.track+(1 if key=="next" else -1),garage.tracks.size())
			garage.save()
		"garage":open_garage()
		"lineup":set_state("lineup")
		"lamps":lamps_on=not lamps_on
		"custom":open_custom()
		"personal":
			if profile.custom:profile.custom=false
			else:garage.load_custom()
			profile.garage[garage.base().id].enabled=profile.custom
			garage.save()
		"choose":browse()
		"more":garage_page=(garage_page+1)%ceili(garage.owned_cars().size()/5.0)
		"resetphoto":
			garage.photo=null
			garage.current_image=null
			garage.draft.cutout=false
			garage.refresh()
		"cutout":
			garage.draft.cutout=not garage.draft.cutout
			garage.refresh()
		"save":
			var title=name_input.text.strip_edges().to_upper()
			garage.draft.name = title if not title.is_empty() else "BARN FIND"
			garage.refresh()
			if garage.commit():
				if editing_heat:
					heat.player.model=garage.player_entry()
					if mode==Cup and not profile.cup.is_empty():
						profile.cup.custom=true
						garage.save()
					field.queue_redraw()
					set_state("race")
				else:set_state("garage")
			else:show_message("COULD NOT SAVE CAR")
		"go":
			if mode==Duel:set_state("events")
			else:start_heat()
		"retry":
			if not demo.is_empty():test_drive(demo.index)
			elif mode==Duel:forfeit()
			else:start_heat(true)
		"helpdone":
			profile.help_seen=true
			garage.save()
			set_state("race")
			sound.play("beep")
		"pause":set_state("pause")
		"resume":set_state("race")
		"options":
			options_from=state
			set_state("options")
		"quit":
			if not demo.is_empty():end_demo()
			elif mode==Duel and state=="pause":forfeit()
			else:set_state("events")
		"home":set_state("home")
		"resetcup":set_state("confirm")
		"confirmed":
			profile.cup={}
			garage.save()
			set_state("events")
		"audio","music","assist","buzz","zoom","difficulty":
			if key=="difficulty":
				if options_from=="pause":
					show_message("CHANGE PACE BETWEEN HEATS")
					return
				profile.difficulty=(profile.difficulty+1)%3
			else: profile[key]=not profile[key]
			sound.enabled=profile.audio
			sound.music_on=profile.music
			if heat and state=="options" and options_from=="pause":
				heat.assist=profile.assist
			if key=="buzz":buzz(35)
			garage.save()

func forfeit():
	var text = dealer.market.close_duel(false)
	set_state("events")
	show_message(text,2.6)

func back():
	match state:
		"touchlist","catalog","listing","workbench","cast","weld","watchlist","rivals":dealer.back()
		"race":set_state("pause")
		"pause":set_state("race")
		"custom":set_state("pause" if editing_heat else "garage")
		"lineup","bomb_shop":set_state("garage")
		"garage":set_state(return_to)
		"options":set_state(options_from)
		"confirm","help","result":set_state("events")
		"home":
			if OS.has_feature("android"):get_tree().quit()
		"finish":
			if demo.is_empty():set_state("result")
			else:end_demo()
		_:set_state("home")

func hit_test(p):
	for item in controls:
		if item[0].has_point(p):return item[1]
	return ""

func pointer(id,point,down,drag=false):
	var p = to_local(point)
	var key=hit_test(p)
	if state=="custom":
		if down and not drag and not key.is_empty():
			name_input.release_focus()
			number_input.release_focus()
		var slider=pressed.get(id,"") if drag or not down else key
		if slider.begins_with("slider"):
			if down:
				pressed[id]=slider
				var bar=ui.paint_bar(int(slider.right(1)))
				garage.set_channel(int(slider.right(1)),(p.x-bar.position.x)/bar.size.x)
			else:pressed.erase(id)
			return
	if state=="race":
		if down:
			if key=="pause" and not drag:action("pause")
			elif key=="zoom" and not drag:action("zoom")
			elif key in ["detonate","launch"]:
				if not drag and countdown<=0 and not heat.solo:
					if key=="launch":launch=true
					else:detonate=true
			else:
				if key=="nitro" and touches.get(id,"")!="nitro":fire=true
				touches[id]=key
		else:touches.erase(id)
		return
	if down:
		if not drag: pressed[id]=key
	else:
		var was = pressed.get(id,"")
		pressed.erase(id)
		if was==key:action(key)

func _input(e):
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION:return
	if not ui or (is_instance_valid(dialog) and dialog.visible):return
	if e is InputEventScreenTouch:pointer(e.index,e.position,e.pressed)
	elif e is InputEventScreenDrag:pointer(e.index,e.position,true,true)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:pointer(-1,e.position,e.pressed)
	elif e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:pointer(-1,e.position,true,true)
	elif e is InputEventKey and e.pressed and not e.echo:
		if name_input and (name_input.has_focus() or number_input.has_focus()):return
		match e.keycode:
			KEY_ESCAPE:back()
			KEY_SPACE:
				if state=="race":fire=true
			KEY_M:
				if state=="race" and countdown<=0 and not heat.solo:launch=true
			KEY_B:
				if state=="race" and countdown<=0 and not heat.solo:detonate=true
			KEY_P:
				if state in ["race","pause"]:back()
			KEY_C:
				if state=="race": action("zoom")
			KEY_ENTER:
				match state:
					"home":action("race")
					"events":action("go")
					"help":action("helpdone")
					"pause":action("resume")
					"result":action("go")

func _notification(what):
	if not is_node_ready():return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(dialog) and dialog.visible:
			dialog.queue_free()
			return
		back()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		touches.clear()
		pressed.clear()
		if state=="race": set_state("pause")
		sound.song.stream_paused=true
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		sound.song.stream_paused=false
		if heat:scenery.render_target_update_mode = SubViewport.UPDATE_ONCE
