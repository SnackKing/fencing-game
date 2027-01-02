extends RefCounted
## A loaded blade bows between the guard and the point on the garment.
##
## During sub-centimetre button compression, keep the clamped contact-onset
## profile so late sweeps and opposition ripostes preserve their forte and bell
## clearance; as axial shortening grows past buckling onset, transition into the
## fundamental single-arch buckling mode of a tapered FIE maraging épée blade
## (stiff forte, flexible foible, moment-free pinned button) via polar closure.
const TAPER := 0.60
const BARREL_START := 0.972
const BUCKLING_ONSET := 0.012 # m, preserves sub-centimetre button-closure contact geometry
const BUCKLING_FULL := 0.052 # m, full single-arch tapered FIE elastica
static var _mode_cache := {}

var part := -1
var fraction := 0.0
var normal := Vector3.ZERO
var anchor := Vector3.ZERO
var plane := Vector3.UP
var shortening := 0.0
var sag := 0.0
var blocked := false
var tangents := PackedFloat64Array()
var onset_tangents := PackedFloat64Array()

static func tapered_mode(n: int) -> PackedFloat64Array:
	if _mode_cache.has(n):
		return (_mode_cache[n] as PackedFloat64Array).duplicate()
	var sub := 8
	var m := n*sub
	var du := 1.0/m
	var y := PackedFloat64Array()
	y.resize(m+1)
	for i in m+1: y[i] = sin(PI*float(i)/m)
	var slope := PackedFloat64Array()
	slope.resize(m+1)
	var y_next := PackedFloat64Array()
	y_next.resize(m+1)
	for _iter in 6:
		slope[0] = 0.0
		for i in m:
			var s := minf((i+0.5)*du,BARREL_START)
			var ei := pow(1.0-TAPER*s,3.0)
			slope[i+1] = slope[i]-(0.5*(y[i]+y[i+1])/ei)*du
		y_next[0] = 0.0
		for i in m:
			y_next[i+1] = y_next[i]+0.5*(slope[i]+slope[i+1])*du
		var end_y := y_next[m]
		var peak := 0.0
		for i in m+1:
			y_next[i] -= end_y*(float(i)/m)
			peak = maxf(peak,y_next[i])
		for i in m+1: y[i] = y_next[i]/peak
	var bow := PackedFloat64Array()
	bow.resize(n)
	for i in n:
		bow[i] = (y[(i+1)*sub]-y[i*sub])/(sub*du)
	var root := absf(bow[0])
	for i in n: bow[i] /= root
	_mode_cache[n] = bow
	return bow.duplicate()

func _init(n: int) -> void:
	tangents = tapered_mode(n)
	onset_tangents.resize(n)
	for i in n:
		onset_tangents[i] = sin(TAU*(i+0.5)/n)

func clear() -> void:
	part = -1
	shortening = 0
	sag = 0
	blocked = false

func bend(points: PackedVector3Array,length: float) -> void:
	if part<0: return
	var chord := anchor-points[0]
	var distance := chord.length()
	if distance>=length or distance<0.001: return
	var forward := chord/distance
	var transverse := plane.slide(forward).normalized()
	if transverse.is_zero_approx(): transverse = forward.cross(Vector3.RIGHT).normalized()
	shortening = length-distance
	var n := tangents.size()
	var ds := length/n
	var custom := onset_tangents.size()!=n or (_mode_cache.has(n) and absf(tangents[0]-(_mode_cache[n] as PackedFloat64Array)[0])>1e-9)
	var bow_t := 1.0 if custom else smoothstep(BUCKLING_ONSET,BUCKLING_FULL,shortening)
	var active := PackedFloat64Array()
	active.resize(n)
	for i in n:
		active[i] = tangents[i] if bow_t>=1.0 else lerpf(onset_tangents[i],tangents[i],bow_t)
	var low := 0.0
	var high := 2.41
	for _iteration in 24:
		var mid := (low+high)*0.5
		var cx := 0.0
		var sy := 0.0
		for weight in active:
			var th := mid*weight
			cx += cos(th)
			sy += sin(th)
		if sqrt(cx*cx+sy*sy)*ds>distance: low = mid
		else: high = mid
	var amplitude := (low+high)*0.5
	var cx := 0.0
	var sy := 0.0
	for weight in active:
		var th := amplitude*weight
		cx += cos(th)
		sy += sin(th)
	var phi := atan2(sy,cx)
	sag = 0
	for i in n:
		var theta := amplitude*active[i]-phi
		points[i+1] = points[i]+(forward*cos(theta)+transverse*sin(theta))*ds
		sag = maxf(sag,(points[i+1]-points[0]).dot(transverse))
