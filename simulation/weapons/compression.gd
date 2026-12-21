extends RefCounted
## A loaded blade bows between the guard and the point on the garment.
## The tangent distribution is antisymmetric, so side offsets cancel exactly.
var part := -1
var fraction := 0.0
var normal := Vector3.ZERO
var anchor := Vector3.ZERO
var plane := Vector3.UP
var shortening := 0.0
var sag := 0.0
var blocked := false
var tangents := PackedFloat64Array()

func _init(n: int) -> void:
	for i in n:
		tangents.append(sin(TAU*(i+0.5)/n))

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
	# Fit angle amplitude to the requested reach without stretching any span.
	var ds := length/tangents.size()
	var low := 0.0
	var high := 2.41
	for iteration in 18:
		var mid := (low+high)*0.5
		var reach := 0.0
		for weight in tangents: reach += cos(mid*weight)
		if reach*ds>distance: low = mid
		else: high = mid
	var amplitude := (low+high)*0.5
	sag = 0
	shortening = length-distance
	for i in tangents.size():
		var theta := amplitude*tangents[i]
		points[i+1] = points[i]+(forward*cos(theta)+transverse*sin(theta))*ds
		sag = maxf(sag,(points[i+1]-points[0]).dot(transverse))
