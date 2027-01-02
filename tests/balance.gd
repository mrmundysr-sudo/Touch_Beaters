extends SceneTree
# Repeatable player inputs, the real travelling field, and fixed track seeds.
# No resources are bought and no user files are read or written.
const Garage = preload("res://game/garage.gd")
const Heat = preload("res://game/heat.gd")

func _initialize():
	var garage=Garage.new(false)
	garage.profile.hero="ray"
	var failures=0
	for pace in 3:
		for style in ["coast","race","tuned"]:
			var places=[0,0,0,0,0]
			var winnings=0
			for i in garage.tracks.size():
				garage.select_car(4) # Red Ink, fastest starter
				var entries=[garage.player_entry()]
				for id in garage.pick_field(i,3*i+1):entries.append(garage.rival_entry(id))
				var settings={"difficulty":pace,"assist":true,"bombs":2,"starts":10,"wins":7}
				var sim=Heat.new(garage.tracks[i],entries,[3,3,3] if style=="tuned" else [0,0,0],settings,false,3230+i)
				var steer=0.0
				if style!="coast":sim.reward(sim.player,1)
				for frame in 4800:
					var c=sim.player
					var bend=sim.road.tangent(c.s).angle_to(sim.road.tangent(c.s+68))
					if frame%9==0 and style!="coast":
						steer=signf(bend) if absf(bend)>0.239 and absf(c.lane)<34 else 0.0
					var boost=style!="coast" and frame%18==0 and absf(bend)<0.32
					var blast=style!="coast" and frame>75 and frame%24==0 and sim.target_count()>0
					sim.tick([steer,false,boost,1.0],blast)
					if sim.complete:break
				if not sim.complete:failures+=1
				places[sim.rank-1]+=1
				winnings+=sim.coins
			print(["Rookie","Local","Outlaw"][pace]," ",style," P1–P5 ",places,"   mean purse $",roundi(winnings/float(garage.tracks.size())))
	quit(failures)
