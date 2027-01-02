extends SceneTree

var app
var out = OS.get_environment("CAPTURE_PATH")
func _initialize():
	if out.is_empty() or not OS.get_cmdline_user_args().has("--smoke") or OS.get_environment("XDG_DATA_HOME").is_empty():
		printerr("Set isolated XDG_DATA_HOME and CAPTURE_PATH and pass -- --smoke.")
		quit(2)
		return
	call_deferred("run")

func wait_draw():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func photo(id):
	app.advance(0.23)
	await wait_draw()
	var image = root.get_texture().get_image()
	image.save_png(out+"/"+id+".png")
	print(id," ",app.state," ",image.get_size())

func run():
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.testing=true
	await photo("home")
	app.action("race")
	await photo("cast")
	app.action("m_face:7")
	await photo("cast_june")
	app.action("m_towns:1")
	await photo("cast_hills")
	app.action("m_towns:1")
	await photo("cast_river")
	app.action("m_face:7")
	app.action("m_hero")
	await photo("events")
	app.action("garage")
	await photo("garage")
	app.action("lineup")
	await photo("lineup")
	app.action("lamps")
	app.advance(0.15)
	await photo("lights")
	app.action("pick4")
	await photo("wedge")
	app.action("pick0")
	app.action("custom")
	app.number_input.text="07"
	app.number_input.text_changed.emit("07")
	app.garage.set_paint("b141ed")
	await photo("custom")
	app.action("save")
	await photo("saved")
	app.garage.profile.cash=1840
	for i in 5:app.dealer.market.tick(["you","dot","ray","mags","ivo"])
	app.garage.profile.mail.clear()
	for i in 4:app.dealer.market.write_mail()
	for id in ["e4","t3","n2","b4","s3"]:app.garage.profile.shelf.append({"uid":app.garage.serial(),"id":id,"cond":81})
	app.garage.ride("boat").faults=["gasket","wasps","second"]
	app.action("m_bench")
	app.action("m_fit:0")
	app.action("m_slot:2")
	await photo("workbench")
	app.action("m_weld")
	app.action("m_kit:2")
	await photo("weld")
	app.action("m_torch")
	app.timer=0
	await photo("plated")
	app.back()
	app.back()
	await photo("garage_faults")
	app.action("m_open")
	await photo("touch_cars")
	app.action("m_catalog")
	await photo("catalog")
	app.action("m_focus:6")
	await photo("catalog_tuktuk")
	app.action("m_preview")
	app.countdown=0
	for i in 90:app.race_tick(1.0/60)
	await photo("loaner")
	app.action("pause")
	app.action("quit")
	app.action("m_section:0")
	app.advance(2.0)
	await photo("catalog_engines")
	app.back()
	app.action("m_ad:1")
	await photo("ad_car")
	app.action("m_watch")
	app.back()
	app.action("m_tab:1")
	await photo("touch_parts")
	app.action("m_ad:2")
	await photo("ad_part")
	app.action("m_fitdeal")
	await photo("fit_quote")
	app.back()
	app.action("m_tab:2")
	app.dealer.market.post({"kind":"part","uid":app.garage.profile.shelf[0].uid,"id":app.garage.profile.shelf[0].id,"cond":81},1)
	await photo("touch_sell")
	app.action("m_tab:3")
	app.action("m_mine:1")
	app.action("m_even")
	await photo("touch_trade")
	app.action("m_tab:4")
	await photo("touch_mail")
	app.action("m_watchlist")
	await photo("watching")
	app.back()
	app.action("m_call:25")
	app.action("m_pack")
	await photo("challenge")
	app.action("m_drivers")
	await photo("rivals")
	app.back()
	app.action("m_bet:1")
	app.action("m_send")
	await photo("stake_parts")
	app.action("m_bet:2")
	await photo("stake_slips")
	app.back()
	app.set_state("home")
	await photo("home_driver")
	for id in ["stepside","shortbus","woody","cab","cone","hearse","mullet","buggy","cruiser","widow"]:
		app.garage.add_car(id,{"faults":[],"parts":{}})
	for car in app.garage.cars.slice(15):
		app.garage.add_car(car.id,{"faults":[],"parts":{}})
	app.garage_page=1
	app.action("lineup")
	await photo("lineup2")
	app.action("more")
	await photo("lineup3")
	app.action("more")
	await photo("lineup4")
	app.action("more")
	await photo("lineup5")
	app.action("pick15")
	await photo("cherry")
	app.action("custom")
	app.number_input.text="007"
	app.number_input.text_changed.emit("007")
	app.garage.set_paint("22bbbe")
	await photo("custom_chevy")
	app.back()
	app.action("lineup")
	app.back()
	app.action("bomb_shop")
	await photo("bombs")
	app.action("back")
	app.action("back")
	app.action("go")
	await photo("help")
	app.action("helpdone")
	app.countdown=0
	for i in range(app.garage.tracks.size()):
		app.profile.track=i
		app.start_heat()
		app.countdown=0
		app.drive_seed=92
		app.camera(0.3)
		app.heat.time=1.0
		await photo("track"+str(i))
		for j in 85:
			app.race_tick(1.0/60)
			app.advance(1.0/60)
		if i==0:
			app.action("zoom")
			await photo("close")
			app.detonate=true
			for j in 8:app.race_tick(1.0/60)
			await photo("blast")
			app.action("zoom")
			app.action("pause")
			await photo("pause")
			app.action("options")
			await photo("options")
			app.back()
			app.action("resume")
	while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
	await photo("finish")
	app.set_state("result")
	await photo("result")
	app.action("quit")
	app.action("cup")
	app.start_heat()
	app.countdown=0
	while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
	app.set_state("result")
	await photo("cup")
	app.set_state("events")
	app.garage.rival("ivo").cash=260
	app.start_duel({"uid":"q","who":"ivo","kind":"duel","want":"","give":"","cash":0,"pink":false,"stake":100,"track":1,"life":3})
	app.countdown=2.0
	await photo("duel_grid")
	app.countdown=0
	while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
	app.set_state("result")
	await photo("duel_result")
	app.action("go")
	app.action("solo")
	app.start_heat()
	app.countdown=0
	while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
	app.set_state("result")
	await photo("solo")
	await satellite_run()
	# Stop one-shot voices too. Disabling new effects does not stop a
	# launch, impact or pickup already playing on the dummy audio thread.
	app.sound.music_on=false
	app.sound.enabled=false
	app.sound.mix(null,false,false,0.05)
	for voice in app.sound.voices:voice.stop()
	await create_timer(0.45).timeout
	app.queue_free()
	await process_frame
	app=null
	await create_timer(0.15).timeout
	quit()

# Real physics and HUD frames at 20 fps. Drive the same heat in both aspect ratios.
func satellite_run():
	app.set_state("events")
	app.action("quick")
	app.garage.select_car(15)
	app.profile.track=0
	app.profile.zoom=false
	app.profile.missiles=1
	app.drive_seed=172
	app.start_heat(true)
	app.countdown=0.75
	app.camera(0.3)
	await wait_draw()
	var dir=OS.get_environment("CLIP_PATH")
	for i in 120:
		if i==43:app.launch=true
		if i==78:app.fire=true
		for j in 3:
			app.race_tick(1.0/60)
			app.advance(1.0/60)
		if dir!="" or i in [48,60,70]:
			await process_frame
			await RenderingServer.frame_post_draw
			var image=root.get_texture().get_image()
			if dir!="":image.save_jpg(dir+"/frame%03d.jpg"%i,0.95)
			if i in [48,60,70]:image.save_png(out+"/missile%d.png"%i)
	if not app.heat.struck:push_error("Satellite smoke run missed its target")
