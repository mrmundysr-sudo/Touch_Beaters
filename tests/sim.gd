extends SceneTree
const Heat = preload("res://game/heat.gd")
func _initialize():
	var cars = JSON.parse_string(FileAccess.get_file_as_string("res://data/cars.json"))
	var tracks = JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks.json"))
	var failures = 0
	for t in tracks:
		for mode in range(3):
			var sim = Heat.new(t,cars,[0,0,0],{"assist":mode<2,"difficulty":1},false,91)
			var rescues = 0
			var dt = 0
			while not sim.complete and dt<60*100:
				var p = sim.player
				var ctrl = [0.0,false,false,1.0]
				if mode==1:
					var bend = sim.road.tangent(p.s).angle_to(sim.road.tangent(p.s+72))
					ctrl[0]=clampf(bend*0.78,-1,1)
					ctrl[2]=absf(bend)<0.24 and sim.time>1.0
				elif mode==2:
					ctrl = sim.ai(p)
					ctrl[3] *= 1.065
				sim.tick(ctrl)
				for e in sim.events:
					if e[0]=="rescue":rescues+=1
				dt+=1
			print(t.id," ",mode,"  ",snapped(sim.time,0.01),"s  P",sim.rank,"  hits ",sim.player.hits," jumps ",sim.player.jumps," rescue ",rescues,"  progress ",sim.cars.map(func(c):return snapped(c.s/sim.road.length,0.01)))
			if not sim.complete or sim.results.size()!=5: failures+=1
	quit(failures)
