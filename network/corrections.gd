extends RefCounted
## A separate display pose carries only the residual of a correction.
## Continuous movement is never buffered by this filter.
const Body = preload("res://simulation/biomechanics/athlete.gd")
var view: Body
var offset := {}
var blade := PackedVector3Array()
var active := false

func setup(body: Body) -> void:
	view = Body.new(body.side,body.hand,body.w.french)
	clear()

func clear() -> void:
	active = false
	offset.clear()
	blade.resize(25)
	blade.fill(Vector3.ZERO)

func correct(body: Body,old: Dictionary,points: PackedVector3Array) -> void:
	if old.hip.distance_to(body.joints.hip)>.12:
		clear()
		return
	for key in body.joints:
		offset[key] = (old[key]+offset.get(key,Vector3.ZERO)-body.joints[key]).limit_length(.045)
	for i in blade.size():
		blade[i] = (points[i]+blade[i]-body.w.points[i]).limit_length(.035)
	active = true

func display(body: Body,dt: float) -> Body:
	if not active: return body
	var decay := exp(-dt/.029)
	for key in body.joints:
		view.joints[key] = body.joints[key]+offset[key]
		offset[key] *= decay
	for i in blade.size():
		view.w.points[i] = body.w.points[i]+blade[i]
		blade[i] *= decay
	view.w.guard = view.w.points[0]
	view.w.palm = view.joints.hand
	view.w.axis = body.w.axis
	view.w.right = body.w.right
	view.w.up = body.w.up
	view.w.roll = body.w.roll
	view.w.extension = body.w.extension
	view.w.button.travel = body.w.button.travel
	view.balance.hand_basis = body.balance.hand_basis
	view.balance.sway = body.balance.sway
	view.balance.breath = body.balance.breath
	view.balance.drive = body.balance.drive
	view.balance.lunge = body.balance.lunge
	view.balance.drop = body.balance.drop
	view.balance.flight = body.balance.flight
	return view
