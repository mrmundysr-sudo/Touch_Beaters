extends SceneTree

var app
var out = OS.get_environment("CAPTURE_PATH")
func _initialize():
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
	await photo("events")
	app.action("garage")
	await photo("garage")
	app.action("custom")
	await photo("custom")
	app.action("back")
	app.action("back")
	app.action("go")
	await photo("help")
	app.action("helpdone")
	app.countdown=0
	for i in range(5):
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
	app.action("solo")
	app.start_heat()
	app.countdown=0
	while app.state=="race" and app.heat.time<65:app.race_tick(1.0/60)
	app.set_state("result")
	await photo("solo")
	app.queue_free()
	await process_frame
	quit()
