extends RefCounted
const Armor = preload("res://game/armor.gd")
const PAINTS = ["24dcd0","ff652d","eebe2a","b9ec48","ee478b","9b82ff","479afe","eee5cf","585c65"]
const SaveFile = "user://profile.json"
const BOMB_LIMIT = preload("res://game/heat.gd").BOMB_LIMIT
const BOMB_PRICE = 25
const MISSILE_PRICE = 110
const MISSILE_LIMIT = preload("res://game/heat.gd").MISSILE_LIMIT
const DEFAULTS = {
	"cash":0,"bombs":2,"missiles":1,"bounties":{},"tunes":{},"driver":0,"track":0,"garage":{},"custom":false,
	"music":true,"audio":true,"buzz":true,"assist":true,"difficulty":1,"zoom":false,
	"best":{},"trophies":0,"starts":0,"wins":0,"hits":0,"cup":{},"help_seen":false,
	"hero":"","owned":["boat","mule","suit","jar","wedge"],"rides":{},"shelf":[],"rivals":{},
	"watch":[],"records":{},"market":{},"mail":[],"news":[],"duel":{},"deals":0,"flips":0,"duels":0,"serial":0,
	"streak":0,"best_streak":0
}
const STARTERS = ["boat","mule","suit","jar","wedge"]
const SHELF_LIMIT = 24
const SLOTS = ["engine","trans","tires","shocks","nitro","bumper"]
var cast = []
var parts = {}
var faults = {}
var rival_cars = {}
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
	cast = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
	for c in cast:
		c.face = load("res://art/cast/"+c.id+".webp")
	for a in JSON.parse_string(FileAccess.get_file_as_string("res://data/parts.json")):parts[a.id]=a
	for a in JSON.parse_string(FileAccess.get_file_as_string("res://data/faults.json")):faults[a.id]=a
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
	repair_save()
	profile.bombs = clampi(int(profile.bombs),0,BOMB_LIMIT)
	profile.missiles = clampi(int(profile.missiles),0,MISSILE_LIMIT)
	profile.difficulty=clampi(profile.difficulty,0,2)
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

# Older saves keep every car they had. Anything a newer catalog doesn't know is dropped.
func repair_save():
	for k in ["deals","flips","duels","serial","streak","best_streak"]:profile[k]=int(profile[k])
	profile.streak=maxi(0,profile.streak)
	profile.best_streak=maxi(profile.best_streak,profile.streak)
	for id in profile.records:
		var record=profile.records[id]
		profile.records[id]=[int(record[0]),int(record[1])]
	profile.owned = profile.owned.filter(func(id):return index_of(id)>=0)
	if profile.owned.is_empty():profile.owned=STARTERS.duplicate()
	profile.shelf = profile.shelf.filter(func(a):return parts.has(a.id))
	for id in profile.rides:
		var r = profile.rides[id]
		r.faults = r.faults.filter(func(f):return faults.has(f))
		for slot in r.parts.keys():
			if not parts.has(r.parts[slot].id):r.parts.erase(slot)
	if person(profile.hero).is_empty():profile.hero=""
	# A stake is only ever held for the length of a heat. Hand it back after a crash.
	if not profile.duel.is_empty():
		profile.cash+=int(profile.duel.get("stake",0))
		profile.duel={}
	if not owns(profile.driver):profile.driver=index_of(profile.owned[0])
	var cup = profile.cup
	# Finish an existing five-stop championship under its original rules.
	if not cup.is_empty():cup.length=clampi(int(cup.get("length",5)),1,tracks.size())
	if not cup.is_empty() and not cup.has("field"):
		# Standings used to be stored by chassis. Hand each row to a named rival.
		cup.field=pick_field(0,profile.starts)
		var mine = cars[int(cup.driver)].id
		for table in ["points","wins"]:
			var fresh = {}
			var n = 0
			for id in cup.get(table,{}):
				if id==mine:fresh["you"]=int(cup[table][id])
				elif n<cup.field.size():
					fresh[cup.field[n]]=int(cup[table][id])
					n+=1
			cup[table]=fresh

func tour_length():
	return int(profile.cup.get("length",tracks.size()))

func index_of(id):
	for i in cars.size():
		if cars[i].id==id:return i
	return -1

func owns(i):
	return profile.owned.has(cars[i].id)

func owned_cars():
	var out = []
	for i in cars.size():
		if owns(i):out.append(i)
	return out

func person(id):
	for c in cast:
		if c.id==id:return c
	return {}

func hero():
	return person(profile.hero)

func perk(key,fallback=0.0):
	var h = hero()
	return fallback if h.is_empty() else h.perk.get(key,fallback)

func serial():
	profile.serial+=1
	return "n%d"%profile.serial

func ride(id):
	if not profile.rides.has(id):profile.rides[id]={"faults":[],"parts":{}}
	return profile.rides[id]

func plates(id):
	var r=ride(id)
	if not r.has("plate"):r.plate=Armor.fresh(0)
	return r.plate

func steel_price(kind):
	return Armor.price(kind,perk("weld",1.0))

func patch_price():
	return Armor.patch_cost(plates(base().id),perk("weld",1.0)*perk("repair",1.0))

func weld(kind:int,patch:=false):
	if kind<0 or kind>=Armor.KITS.size():return false
	var r=ride(base().id)
	var old=plates(base().id)
	var cost=steel_price(kind)
	var next=Armor.fresh(kind)
	if patch:
		if kind!=old.kind or not Armor.patchable(old):return false
		cost=patch_price()
		next.patches=int(old.patches)+1
		next.hp=Armor.ceiling(next)
	elif kind==old.kind and (kind==0 or old.hp==100):return false
	if cost>profile.cash:return false
	profile.cash-=cost
	r.plate=next
	save()
	if save_failed:
		profile.cash+=cost
		r.plate=old
		return false
	return true

func tune_of(id):
	return profile.tunes.get(id,[0,0,0])

func part_power(a):
	return lerpf(0.5,1.0,clampf(a.cond/100.0,0.0,1.0))

# Everything bolted to a chassis, minus everything wrong with it.
func total(r):
	var out = {"speed":0.0,"grip":0.0,"mass":0.0,"launch":0.0,"nitro":0.0,"land":0.0,"mud":0.0}
	var kit=Armor.kit(r.get("plate",{}))
	out.speed-=kit.drag
	out.mass+=kit.weight/1000.0
	for slot in r.parts:
		var a = r.parts[slot]
		for k in parts[a.id].fx:out[k]+=parts[a.id].fx[k]*part_power(a)
	for f in r.faults:
		for k in faults[f].fx:out[k]+=faults[f].fx[k]
	return out

func mods():
	var out = total(ride(base().id))
	for k in ["grip","mass","nitro","land","mud","launch"]:out[k]+=perk(k)
	out.wear=perk("wear",1.0)
	out.recover=perk("recover",1.0)
	out.hit=perk("hit",1.0)
	out.drift=perk("drift",1.0)
	return out

func rating(id,r=null,levels=null):
	var c = cars[index_of(id)]
	if r==null:r=ride(id)
	if levels==null:levels=tune_of(id)
	var t = total(r)
	var n = (c.speed+t.speed/5.4+levels[0]*0.93)*11.0+(c.bite+t.grip+levels[1]*0.85)*8.0+(c.mass+(t.mass+levels[2]*0.06)/0.076)*4.0
	return maxi(1,roundi(n+t.launch*70.0+t.nitro*110.0+t.land*45.0+t.mud*10.0))

func part_value(a):
	return snappedi(int(parts[a.id].price*(0.32+0.68*a.cond/100.0)),5)

func fix_cost(id,fault,discount=true):
	var k = perk("repair",1.0) if discount else 1.0
	return maxi(5,snappedi(int(faults[fault].cost*(0.62+cars[index_of(id)].price/1700.0)*k),5))

func car_value(id,r=null,levels=null):
	var c = cars[index_of(id)]
	if r==null:r=ride(id)
	if levels==null:levels=tune_of(id)
	var n = float(c.price)
	if r.has("plate"):n+=Armor.kit(r.plate).cash*r.plate.hp*0.005
	for k in levels:n+=int(k)*55
	for slot in r.parts:n+=part_value(r.parts[slot])*0.75
	for f in r.faults:n-=fix_cost(id,f,false)*1.05
	return maxi(snappedi(int(c.price*0.18),5),snappedi(int(n),5))

func repair(fault):
	var r = ride(base().id)
	var cost = fix_cost(base().id,fault)
	if not r.faults.has(fault) or profile.cash<cost:return false
	profile.cash-=cost
	r.faults.erase(fault)
	save()
	return true

func shelf_part(uid):
	for a in profile.shelf:
		if a.uid==uid:return a
	return null

func install(uid):
	var a = shelf_part(uid)
	if a==null:return false
	var r = ride(base().id)
	var slot = parts[a.id].slot
	profile.shelf.erase(a)
	if r.parts.has(slot):profile.shelf.append(r.parts[slot])
	r.parts[slot]=a
	save()
	return true

func uninstall(slot):
	var r = ride(base().id)
	if not r.parts.has(slot) or profile.shelf.size()>=SHELF_LIMIT:return false
	profile.shelf.append(r.parts[slot])
	r.parts.erase(slot)
	save()
	return true

func add_car(id,r,levels=[0,0,0]):
	if not profile.owned.has(id):profile.owned.append(id)
	profile.rides[id]=r
	profile.tunes[id]=levels.duplicate()

# The saved paint design stays on file, so buying the chassis back restores it.
func remove_car(id):
	profile.owned.erase(id)
	profile.rides.erase(id)
	profile.tunes.erase(id)
	if profile.garage.has(id):profile.garage[id].enabled=false
	if base().id==id:select_car(index_of(profile.owned[0]))

func tour_car():
	return "" if profile.cup.is_empty() else cars[int(profile.cup.driver)].id

func can_part_with(id):
	return profile.owned.size()>1 and profile.owned.has(id) and tour_car()!=id

func rival(id):
	if not profile.rivals.has(id):
		profile.rivals[id]={"car":person(id).car,"power":0,"cash":260,"mood":0,"shelf":[]}
	var r=profile.rivals[id]
	if not r.has("plate"):r.plate=Armor.fresh(0)
	if r.has("build"):r.build.plate=r.plate
	return r

# Two hometown racers show up at every stop. The rest of the grid travels.
func pick_field(at,turn):
	var home = []
	var away = []
	for c in cast:
		if c.id==profile.hero:continue
		if c.town==tracks[at].id:home.append(c.id)
		else:away.append(c.id)
	var out = home.duplicate()
	var i = 0
	while out.size()<4:
		out.append(away[posmod(int(turn)*2+i*3,away.size())])
		away.erase(out.back())
		i+=1
	return out

func rival_entry(id):
	var who = person(id)
	var r = rival(id)
	var c = rival_cars.get(id)
	if c==null or c.id!=r.car:
		var stock = cars[index_of(r.car)]
		c = stock.duplicate()
		c.paint=who.paint
		c.number=who.number
		c.source_color=stock.paint
		c.sample=stock.paint
		c.has_photo=false
		c.cutout=false
		c.originals=[stock.portrait,stock.sprite]
		c.finalized=true
		c.racer=id
		c.driver=who.short
		rival_cars[id]=c
	var n = float(r.power)
	var steel=Armor.kit(r.plate)
	c.plate=r.plate
	c.mods={"speed":n*2.3-steel.drag,"grip":n*0.16,"mass":n*0.012+steel.weight/1000.0,"launch":n*0.03}
	for k in ["land","nitro","mud","hit","drift","grip","mass","launch","wear","recover"]:
		if who.perk.has(k):c.mods[k]=c.mods.get(k,0.0)+who.perk[k]
	# If a driver took one of your cars, the installed parts and tune come too.
	if r.has("build"):
		var extra=total(r.build)
		extra.speed+=steel.drag+r.levels[0]*5.0
		extra.grip+=r.levels[1]*0.85
		extra.mass+=r.levels[2]*0.06-steel.weight/1000.0
		for key in extra:c.mods[key]=c.mods.get(key,0.0)+extra[key]
	c.home=who.town
	return c

func player_entry():
	var c = active() if profile.custom else base().duplicate()
	# Race state belongs to this heat, never to a reusable stock sprite.
	c.plate=plates(c.id)
	c.mods=mods()
	c.racer="you"
	c.driver="YOU"
	return c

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

func missile_capacity():
	return maxi(0,mini(MISSILE_LIMIT-profile.missiles,int(profile.cash/MISSILE_PRICE)))

func buy_missile():
	if missile_capacity()<1:return false
	profile.cash-=MISSILE_PRICE
	profile.missiles+=1
	save()
	if save_failed:
		profile.cash+=MISSILE_PRICE
		profile.missiles-=1
	return not save_failed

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
	draft={"name":base().name,"paint":base().paint,"number":base().number,"cutout":false,"file":"","sample":base().paint,"stripe":0,"accent":"fff1ce"}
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
	custom_car.stripe=int(draft.stripe)
	custom_car.accent=draft.accent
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
