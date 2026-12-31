extends RefCounted

# Closed uniform arc-length lookup. Restrict projection to the driver's current
# neighborhood, so the two passes through the figure eight remain independent.
var spec: Dictionary
var points := PackedVector2Array()
var tangents := PackedVector2Array()
var count: int
var step: float
var length: float
var width: float

func _init(data: Dictionary):
	spec = data
	width = data.width
	var controls := PackedVector2Array()
	for p in spec.points:
		controls.append(Vector2(p[0],p[1]))
	var path := Curve2D.new()
	path.bake_interval = 2.5
	var n = controls.size()
	for i in range(n+1):
		var handle = (controls[(i+1)%n] - controls[(i-1+n)%n]) / 6.0
		path.add_point(controls[i%n], -handle, handle)
	length = path.get_baked_length()
	count = roundi(length / 7.0)
	step = length / count
	for i in range(count):
		points.append(path.sample_baked(i * step))
	for i in range(count):
		tangents.append((points[(i+1)%count] - points[i-1]).normalized())

func tangent(s:float) -> Vector2:
	var f = fposmod(s/step,count)
	var i = int(f)
	return tangents[i].lerp(tangents[(i+1)%count],f-i).normalized()

func pos(s:float, lane:=0.0) -> Vector2:
	var f = fposmod(s/step,count)
	var i = int(f)
	var p = points[i].lerp(points[(i+1)%count],f-i)
	if lane != 0:
		p += tangent(s).rotated(PI/2) * lane
	return p

func project(p:Vector2, prev:float) -> float:
	var near = roundi(prev / step)
	var best = INF
	var result = prev
	for j in range(near-6, near+7):
		var idx = posmod(j,count)
		var a = points[idx]
		var seg = points[(idx+1)%count] - a
		var t = clampf((p-a).dot(seg) / seg.length_squared(), 0, 1)
		var d = p.distance_squared_to(a+seg*t)
		if d < best:
			best = d
			result = (j+t) * step
	return result

func offset(p:Vector2,s:float) -> float:
	return tangent(s).cross(p - pos(s))

func loop_delta(s:float, goal:float) -> float:
	return fposmod(goal-s+length*0.5,length)-length*0.5

func at_crossing(p:Vector2, radius:float) -> bool:
	for center in spec.get("crossings",[]):
		if p.distance_squared_to(Vector2(center[0],center[1])) < radius*radius:return true
	return false
