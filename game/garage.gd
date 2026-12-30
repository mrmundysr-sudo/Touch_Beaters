extends RefCounted
const PAINTS = ["24dcd0","ff652d","eebe2a","b9ec48","ee478b","9b82ff","479afe","eee5cf","585c65"]
const SaveFile = "user://profile.json"
const BOMB_LIMIT = preload("res://game/heat.gd").BOMB_LIMIT
const BOMB_PRICE = 25
const DEFAULTS = {
	"cash":0,"bombs":2,"bounties":{},"tunes":{},"driver":0,"track":0,"garage":{},"custom":false,
	"music":true,"audio":true,"buzz":true,"assist":true,"difficulty":1,"zoom":false,
	"best":{},"trophies":0,"starts":0,"wins":0,"hits":0,"cup":{},"help_seen":false
}
var profile = DEFAULTS.duplicate(true)
var cars = []
var tracks = []
var built = {}
var draft
var photo: Image
var current_image
var custom_car
var palette = PAINTS.duplicate()
var save_failed = false
var cutout_cache
var hsv=Vector3.ZERO

func _init(read_save := true):
	cars = JSON.parse_string(FileAccess.get_file_as_string("res://data/cars.json"))
	tracks = JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks.json"))
	for c in cars:
		c.sprite = load("res://art/cars/"+c.body+".webp")
		c.race_size = body_size(c)
		var trim = PackedVector2Array()
		for pt in c.get("brightwork",[]):
			trim.append((Vector2(pt[0],pt[1])-Vector2(0.5,0.5))*c.race_size)
		c.trim = trim
		c.portrait = load("res://art/cars/"+c.card+".webp")
	for t in tracks:
		t.panorama = load("res://art/towns/"+t.view+".webp")
	if read_save:
		for path in [SaveFile,SaveFile+".bak"]:
			if not FileAccess.file_exists(path):continue
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(data)==TYPE_DICTIONARY:
				profile.merge(data,true)
				break
	for k in ["track","driver","difficulty","cash","trophies","wins","hits","starts"]:
		profile[k]=int(profile[k])
	profile.driver = clampi(profile.driver,0,cars.size()-1)
	profile.bombs = clampi(int(profile.bombs),0,BOMB_LIMIT)
	profile.track = clampi(profile.track,0,tracks.size()-1)
	var driver=profile.driver
	var was_custom=profile.custom
	for i in cars.size():
		if profile.garage.get(cars[i].id,{}).get("enabled",false):
			profile.driver=i
			load_custom()
	profile.driver=driver
	profile.custom=was_custom
	if was_custom: load_custom()

func save():
	var out = FileAccess.open(SaveFile+".tmp",FileAccess.WRITE)
	if out==null:
		save_failed = true
		return
	out.store_string(JSON.stringify(profile))
	out.flush()
	save_failed = out.get_error()!=OK
	out.close()
	if save_failed: return
	var dir = DirAccess.open("user://")
	if dir.file_exists("profile.json"):
		if dir.rename("profile.json","profile.json.bak")!=OK:
			save_failed=true
			return
	save_failed = dir.rename("profile.json.tmp","profile.json")!=OK

func base():
	return cars[profile.driver]

func active():
	if profile.custom and built.has(base().id):
		return built[base().id]
	return base()

func car_at(i):
	if i==profile.driver:return active()
	var id=cars[i].id
	if profile.garage.get(id,{}).get("enabled",false):
		return built.get(id,cars[i])
	return cars[i]

func select_car(i):
	profile.driver=i
	profile.custom=profile.garage.get(base().id,{}).get("enabled",false)
	if profile.custom:load_custom()

func tune():
	var key = base().id
	if not profile.tunes.has(key):profile.tunes[key]=[0,0,0]
	return profile.tunes[key]

func price(i):
	return 120+int(tune()[i])*105

func buy(i):
	if int(tune()[i])>=3 or profile.cash<price(i):return false
	profile.cash -= price(i)
	tune()[i] += 1
	save()
	return true

func bomb_capacity():
	return maxi(0,mini(BOMB_LIMIT-profile.bombs,int(profile.cash/BOMB_PRICE)))

func buy_bombs(n:int):
	if n<1 or n>bomb_capacity():return false
	profile.cash-=n*BOMB_PRICE
	profile.bombs+=n
	save()
	if save_failed:
		profile.cash+=n*BOMB_PRICE
		profile.bombs-=n
	return not save_failed

func load_custom():
	var id = base().id
	if not profile.garage.has(id):
		profile.custom = false
		return
	if not built.has(id):
		edit()
		custom_car.finalized=true
		built[id] = custom_car
	profile.custom = true

func set_paint(code):
	draft.paint=code
	var c=Color(code)
	hsv=Vector3(c.h,c.s,c.v)
	refresh()

func set_channel(i,amount):
	hsv[i]=clampf(amount,0,1)
	draft.paint=Color.from_hsv(hsv.x,hsv.y,hsv.z).to_html(false)
	refresh()

func set_number(code):
	var clean=""
	for digit in str(code):
		if digit in "0123456789" and clean.length()<3:clean+=digit
	draft.number=clean if not clean.is_empty() else base().number
	refresh()
	return clean

func edit(from_stock:=false):
	var id = base().id
	draft={"name":base().name,"paint":base().paint,"number":base().number,"cutout":false,"file":"","sample":base().paint}
	if not from_stock:draft.merge(profile.garage.get(id,{}),true)
	cutout_cache=null
	photo = null
	current_image = null
	palette = PAINTS.duplicate()
	if draft.file!="" and FileAccess.file_exists("user://"+draft.file):
		photo=Image.load_from_file("user://"+draft.file)
		if photo!=null:current_image = ImageTexture.create_from_image(photo)
	if not palette.has(base().paint):palette.append(base().paint)
	set_paint(draft.paint)

func import_picture(path):
	var file = FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>25165824:return false
	var bytes = file.get_buffer(file.get_length())
	var img = Image.new()
	var err = ERR_FILE_UNRECOGNIZED
	if bytes.size()>=12:
		if bytes[0]==137: err=img.load_png_from_buffer(bytes)
		elif bytes[0]==255: err=img.load_jpg_from_buffer(bytes)
		elif bytes.slice(0,4).get_string_from_ascii()=="RIFF":err=img.load_webp_from_buffer(bytes)
	if err!=OK or img.is_empty() or img.get_width()<8 or img.get_height()<8: return false
	if maxi(img.get_width(),img.get_height())>896:
		var ratio = 896.0/maxi(img.get_width(),img.get_height())
		img.resize(maxi(1,roundi(img.get_width()*ratio)),maxi(1,roundi(img.get_height()*ratio)),Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)
	if not img.get_used_rect().has_area():return false
	cutout_cache=null
	photo = img
	current_image = ImageTexture.create_from_image(photo)
	draft.cutout = img.detect_alpha()!=Image.ALPHA_NONE and img.get_height()>img.get_width()
	var sample = img.duplicate()
	sample.resize(24,24,Image.INTERPOLATE_BILINEAR)
	var colors = {}
	for x in range(4,20):
		for y in range(6,18):
			var p = sample.get_pixel(x,y)
			if p.a<0.8:continue
			var k = int(p.h*16.0)
			colors[k]=colors.get(k,0.0)+p.s*p.s*p.v
	var paint = Color("aaa39a")
	if not colors.is_empty() and colors.values().max()>0.85:
		paint=Color.from_hsv((colors.find_key(colors.values().max())+0.45)/16.0,0.79,0.94)
	draft.sample=paint.to_html(false)
	palette = PAINTS.duplicate()
	palette.append(draft.sample)
	set_paint(draft.sample)
	return true

# Keep the illustrated waist, fender flares and overhangs at every scale.
# Only the art varies. Contact and steering are still defined in Heat.
static func body_size(car) -> Vector2:
	var native: Vector2 = car.sprite.get_size()
	var length = clampf(car.get("race_length",50.0),40.0,60.0)
	return native * minf(length/native.y,32.0/native.x)

func refresh():
	custom_car = base().duplicate()
	custom_car.name = draft.name
	custom_car.paint = draft.paint
	custom_car.tag = "OWNER BUILT  /  "+base().tag
	custom_car.ad = "Built in your own garage.\nAny dents from here are yours."
	custom_car.number=draft.number
	custom_car.source_color=base().paint
	custom_car.sample=draft.sample
	custom_car.has_photo=current_image!=null
	custom_car.cutout=draft.cutout and photo!=null
	if current_image:custom_car.portrait = current_image
	if custom_car.cutout:
		if not cutout_cache:
			var cutout = photo.get_region(photo.get_used_rect())
			var factor = 250.0/maxi(cutout.get_width(),cutout.get_height())
			cutout.resize(maxi(1,roundi(cutout.get_width()*factor)),maxi(1,roundi(cutout.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
			cutout.generate_mipmaps()
			cutout_cache=ImageTexture.create_from_image(cutout)
		custom_car.sprite = cutout_cache
		custom_car.race_size = body_size(custom_car)
		custom_car.lamps = {"type":"beam","x":0.25,"y":0.04}
		custom_car.trim = PackedVector2Array()
	custom_car.originals=[custom_car.portrait,custom_car.sprite]

func commit():
	if photo:
		draft.file = "custom_"+base().id+".png"
		if photo.save_png("user://"+draft.file)!=OK:return false
	else:
		draft.file = ""
	draft.enabled=true
	custom_car.finalized=true
	profile.garage[base().id] = draft.duplicate()
	built[base().id] = custom_car
	profile.custom = true
	save()
	return not save_failed

func ghost_key():
	return tracks[profile.track].id+"_"+base().id

func ghost():
	var path = "user://"+ghost_key()+".run"
	if not FileAccess.file_exists(path):return []
	var output = JSON.parse_string(FileAccess.get_file_as_string(path))
	return output if typeof(output)==TYPE_ARRAY else []

func save_ghost(heat):
	var path = "user://"+ghost_key()+".run"
	var file = FileAccess.open(path,FileAccess.WRITE)
	if not file:return false
	var frames = []
	for a in heat.recording:
		frames.append([snappedf(a.x,0.1),snappedf(a.y,0.1),snappedf(a.z,0.001)])
	file.store_string(JSON.stringify(frames))
	file.close()
	return true
