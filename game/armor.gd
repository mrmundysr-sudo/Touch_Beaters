extends RefCounted
# Each kit is a matched set of scrap plates welded to one body.
# Speed is in track units/sec. The weight shown in the shop uses 1000 lb per mass unit.
const KITS = [
	{"name":"BARE METAL","cash":0,"weight":0,"drag":0,"block":0.0,"wear":0,"ink":"adaa94","quip":"The factory warranty expired in 1978."},
	{"name":"FRIDGE DOORS","cash":95,"weight":55,"drag":4,"block":0.34,"wear":32,"ink":"3cbfb8","quip":"Comes with a magnet from Myrtle Beach."},
	{"name":"ROAD BARRIERS","cash":185,"weight":110,"drag":8,"block":0.52,"wear":24,"ink":"ffbc21","quip":"The county would like these back by Monday."},
	{"name":"TUGBOAT HULL","cash":320,"weight":180,"drag":14,"block":0.70,"wear":18,"ink":"8798ac","quip":"Still has the right of way in international waters."}
]
const PATCHES = 2

static func fresh(kind):
	return {"kind":int(kind),"hp":100 if kind else 0,"patches":0}

static func kit(plate):
	return KITS[int(plate.get("kind",0))]

static func ceiling(plate):
	return 100-int(plate.get("patches",0))*15

static func block(plate):
	var hp=int(plate.get("hp",0))
	if hp<=0:return 0.0
	return kit(plate).block*(0.45+0.55*hp/100.0)

static func hit(plate,wear):
	if block(plate)>0:
		plate.hp=maxi(0,int(plate.hp)-roundi(kit(plate).wear*wear))

static func patchable(plate):
	if block(plate)<=0 or plate.patches>=PATCHES:return false
	return plate.hp<ceiling(plate)-15

static func price(kind,discount):
	return snappedi(roundi(KITS[int(kind)].cash*discount),5)

static func patch_cost(plate,discount):
	return maxi(5,snappedi(roundi(kit(plate).cash*0.22*discount),5))
