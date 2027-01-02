extends SceneTree
# Exercise actual button targets at different canvas widths and safe margins.
# Each action waits for the UI to rebuild its hit list before the next press.
var app
var checks=0
var fails=0

func _initialize():
	if OS.get_environment("BEATERS_TEST_PROFILE")!="isolated" or not OS.get_cmdline_user_args().has("--smoke"):
		printerr("Use tests/verify.sh for an isolated test profile.")
		quit(2)
		return
	call_deferred('go')

func check(ok,why):
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL ",why)

func redraw_ui():
	app.advance(0.25)
	await process_frame
	await process_frame

func seen(what):
	for x in app.controls:
		if x[1]==what:return x[0]
	return Rect2()

func tap(key):
	var r=seen(key)
	var xy=r.get_center()
	check(r.has_area() and app.hit_test(xy)==key and xy.x>0 and xy.x<app.screen_w and xy.y>0 and xy.y<720,"tap "+key+" "+app.state)
	app.pointer(2,app.to_global(xy),true)
	app.pointer(2,app.to_global(xy),false)
	await redraw_ui()

func inspect(state):
	check(app.state==state,"state wanted "+state+" actual "+app.state)
	for item in app.controls:
		var xy=item[0].get_center()
		check(item[0].has_area() and app.hit_test(xy)==item[1],"tap center "+str(item))

func go():
	app=load('res://main.tscn').instantiate()
	root.add_child(app)
	app.profile.hero="june"
	app.profile.help_seen=true
	for screen in [[1280,50],[1280,120],[1480,90],[1560,50],[1600,105],[1720,86],[1800,120]]:
		app.screen_w=float(screen[0])
		app.margin=float(screen[1])
		app.set_state('home')
		app.profile.cash=1200
		app.profile.missiles=0
		app.profile.bombs=2
		app.profile.track=0
		app.profile.zoom=false
		await redraw_ui()
		await tap("garage")
		inspect("garage")
		await tap("bomb_shop")
		inspect("bomb_shop")
		await tap("missile_order")
		check(app.profile.missiles==1 and app.profile.cash==1090,"paid once")
		await tap("back")
		await tap("m_open")
		inspect("touchlist")
		await tap("m_catalog")
		inspect("catalog")
		await tap("m_focus:8")
		await tap("m_preview")
		inspect("race")
		await tap("pause")
		inspect("pause")
		await tap("quit")
		inspect("catalog")
		await tap("m_sheet:1")
		inspect("catalog")
		for i in 6:
			await tap("m_section:%d"%i)
			inspect("catalog")
		await tap("back")
		inspect("touchlist")
		await tap("m_tab:1")
		await tap("m_ad:0")
		inspect("listing")
		await tap("back")
		await tap("m_tab:2")
		inspect("touchlist")
		await tap("m_buyer")
		check(app.dealer.tab=="trade" and app.dealer.cash<0,"rival quote")
		inspect("touchlist")
		await tap("back")
		inspect("garage")
		app.mode=app.Quick
		app.drive_seed=1907
		app.start_heat(true)
		app.countdown=0
		await redraw_ui()
		inspect("race")
		for key in ["left","right","launch","detonate","nitro","drift"]:
			check(seen(key).size.x>95 and seen(key).size.y>95,"comfortable "+key)
		await tap("launch")
		app.race_tick(1.0/60)
		await redraw_ui()
		check(app.profile.missiles==0 and app.heat.lock_id>0,"missile on tap")
		await tap("zoom")
		inspect("race")
		for i in app.heat.FLIGHT_TICKS:app.race_tick(1.0/60)
		await redraw_ui()
		check(app.heat.struck,"mobile hit")
		print("Layout ",screen," total checks ",checks," failures ",fails)
	app.queue_free()
	await process_frame
	quit(1 if fails else 0)
