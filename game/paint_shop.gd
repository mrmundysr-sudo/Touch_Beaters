extends Node

signal ready_to_race

# Two offscreen passes share the live color, number and source art.
# Bake once after saving so a race only draws ordinary mipmapped textures.
const Paint = preload("res://game/paint.gdshader")
const Typeface = preload("res://fonts/barlow-condensed/head.ttf")
const Cream = Color("fff1ce")
const Ink = Color("071624")
var specs = JSON.parse_string(FileAccess.get_file_as_string("res://data/paint.json"))
var targets = []
var last
var waiting = false

class Stamp extends Node2D:
	var digits = ""
	var axes = Transform2D.IDENTITY
	var plate = false
	var accent: Color
	var style=0
	var base_color: Color
	func _draw():
		var dark = base_color.r*0.31+base_color.g*0.58+base_color.b*0.11 < 0.58
		var ink = Cream if dark else Ink
		draw_set_transform_matrix(axes)
		if plate:
			# Hand-painted door panel, aligned to the perspective of this car.
			draw_rect(Rect2(-0.035,-0.03,1.07,1.06),Ink)
			draw_rect(Rect2(0,0,1,1),base_color)
			draw_rect(Rect2(0,0,1,0.023),Color(1,1,1,0.42))
			if style:
				for y in [0.027,0.92]:
					draw_rect(Rect2(0.04,y,0.92,0.055),accent)
			for i in [0.055,0.945]:
				for j in [0.048,0.952]:
					draw_circle(Vector2(i,j),0.018,ink)
			var flecks=RandomNumberGenerator.new()
			flecks.seed=42
			for j in 110:
				var dot=Vector2(flecks.randf(),flecks.randf())
				draw_rect(Rect2(dot,Vector2(0.017,0.013)),Color(Ink if j%3 else Cream,0.26))
		var width = Typeface.get_string_size(digits,HORIZONTAL_ALIGNMENT_LEFT,-1,112).x
		var sx = (0.60 if digits.length()==1 else (0.88 if plate else 0.96))/maxf(1.0,width)
		var sy = (0.78 if plate else 0.94)/79.0
		var skew = 0.105 if plate else 0.22
		var basis = Transform2D(Vector2(sx,0),Vector2(-skew*sy,sy),Vector2(0.5,0.5))
		draw_set_transform_matrix(axes*basis)
		var pos=Vector2(-width*0.5,39)
		draw_string_outline(Typeface,pos,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,112,4,Color(Ink if dark else Cream,0.55))
		draw_string(Typeface,pos,digits,HORIZONTAL_ALIGNMENT_LEFT,-1,112,ink)

func _ready():
	for i in 2:
		var view = SubViewport.new()
		view.transparent_bg=true
		view.disable_3d=true
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(view)
		var base=Sprite2D.new()
		base.centered=false
		view.add_child(base)
		var panel=Polygon2D.new()
		panel.material=ShaderMaterial.new()
		panel.material.shader=Paint
		view.add_child(panel)
		var trim=Node2D.new()
		view.add_child(trim)
		var print_layer=Stamp.new()
		view.add_child(print_layer)
		targets.append({"view":view,"base":base,"panel":panel,"trim":trim,"stamp":print_layer})

func render(car):
	if not car.has("originals") or car.get("baked",false):return
	if not is_same(last,car):
		last=car
		build(car,0)
		build(car,1)
	if car.get("finalized",false) and not waiting:
		waiting=true
		RenderingServer.frame_post_draw.connect(freeze,CONNECT_ONE_SHOT)

func freeze():
	waiting=false
	if not last or not last.get("finalized",false):return
	for i in 2:
		var image = targets[i].view.get_texture().get_image()
		if image==null or image.is_empty():return
		image.generate_mipmaps()
		last[["portrait","sprite"][i]]=ImageTexture.create_from_image(image)
	last.baked=true
	last=null
	ready_to_race.emit()

func build(car,i):
	var view=targets[i].view
	var panel=targets[i].panel
	var base=targets[i].base
	var stamp=targets[i].stamp
	var trim=targets[i].trim
	var tex:Texture2D=car.originals[i]
	var dim=tex.get_size()
	var spec=specs.get(car.id,{})
	var imported=car.has_photo and (i==0 or car.cutout)
	var card=i==0
	var door=spec.get("door",[310,216,376,216,310,290])
	var roof=spec.get("roof",[51,161,149,242])
	var roof_box=Vector4.ZERO
	var paint=Color(car.paint)
	var shell=PackedVector2Array()
	var scale_by=dim/435.0
	for piece in trim.get_children():piece.hide()
	if card and not imported and spec.has("shell"):
		var path=spec.shell
		for j in range(0,path.size(),2):
			shell.append(Vector2(path[j],path[j+1])*scale_by)
		var protected=spec.get("preserve",[])
		for j in protected.size():
			# Keep windows, lights, primer and chrome in the original inks.
			if j>=trim.get_child_count():trim.add_child(Polygon2D.new())
			var piece=trim.get_child(j)
			piece.texture=tex
			var points=PackedVector2Array()
			for k in range(0,protected[j].size(),2):
				points.append(Vector2(protected[j][k],protected[j][k+1])*scale_by)
			piece.polygon=points
			piece.uv=points
			piece.show()
	base.visible=not shell.is_empty()
	base.texture=tex
	if shell.is_empty():shell=PackedVector2Array([Vector2.ZERO,Vector2(dim.x,0),dim,Vector2(0,dim.y)])
	view.size=Vector2i(dim)
	panel.texture=tex
	panel.polygon=shell
	panel.uv=shell
	panel.material.set_shader_parameter("coat",paint)
	stamp.accent=Color(car.get("accent","fff1ce"))
	stamp.style=int(car.get("stripe",0))
	panel.material.set_shader_parameter("stripe",stamp.style)
	panel.material.set_shader_parameter("accent",stamp.accent)
	panel.material.set_shader_parameter("card",card)
	panel.material.set_shader_parameter("key",Color(car.sample if imported else spec.get("key",car.source_color)))
	panel.material.set_shader_parameter("gain",1.15 if imported else spec.get("gain",1.69 if car.id=="suit" else 1.15))
	panel.material.set_shader_parameter("isolate_trim",not card and not imported)
	stamp.digits=car.number
	stamp.plate=card or imported
	stamp.base_color=paint.darkened(0.1) if card else paint
	var a:Vector2
	var b:Vector2
	var c:Vector2
	if card and imported and not car.cutout:
		var size=minf(dim.y,dim.x)*0.24
		a=Vector2(dim.x-size*1.28,dim.y-size*0.91)
		b=a+Vector2(size,0)
		c=a+Vector2(-0.05,0.72)*size
	elif card and not imported:
		a=Vector2(door[0],door[1])*scale_by
		b=Vector2(door[2],door[3])*scale_by
		c=Vector2(door[4],door[5])*scale_by
		if car.id=="suit": stamp.base_color=Cream.darkened(0.07)
	elif imported:
		a=dim*Vector2(0.247,0.40)
		b=dim*Vector2(0.753,0.40)
		c=dim*Vector2(0.247,0.61)
	else:
		roof_box=Vector4(roof[0]/200.0,roof[1]/400.0,roof[2]/200.0,roof[3]/400.0)
		a=dim*Vector2(roof_box.x,roof_box.y)
		b=dim*Vector2(roof_box.z,roof_box.y)
		c=dim*Vector2(roof_box.x,roof_box.w)
		if car.id=="mule" or spec.get("pale_roof",false):stamp.base_color=Cream
	stamp.axes=Transform2D(b-a,c-a,a)
	stamp.queue_redraw()
	panel.material.set_shader_parameter("clean_roof",roof_box)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	car[["portrait","sprite"][i]]=view.get_texture()
