extends RefCounted
## Front-plane projection of the finish, with left/right as the player sees
## them. Poses are illustrative, never used to drive or grade the athlete.
const EDGE := Color("152639")
const STEEL := Color("8eabc5")
const CLOTH := Color("c9dae7")
const TIP := Color("47f4bb")
# Projected bell and point, in metres from centre and above the floor.
const POSES := [
	[Vector2(-.115,1.52),Vector2(-.33,.93)],
	[Vector2(.25,1.18),Vector2(.18,.79)],
	[Vector2(.25,1.24),Vector2(.41,1.60)],
	[Vector2(-.15,1.24),Vector2(-.30,1.60)],
	[Vector2(-.14,1.19),Vector2(-.52,.95)],
	[Vector2(.23,1.24),Vector2(.28,1.62)],
	[Vector2(-.12,1.18),Vector2(-.20,.78)],
	[Vector2(.25,1.18),Vector2(.24,.77)],
	[Vector2(.15,1.67),Vector2(-.53,1.72)]
]

static func sleeve(o,a: Vector2,b: Vector2,width: float,color: Color) -> void:
	for i in 2:
		var w := width+4 if i==0 else width
		var tint := EDGE if i==0 else color
		o.draw_line(a,b,tint,w,true)
		for v in [a,b]: o.draw_circle(v,w*.5,tint,true,-1,true)

static func draw(o,p,hand: float) -> void:
	var center := Vector2(1682,248)
	var flip := Vector2(hand,1.)
	var pose: Array = POSES[p.number-1]
	var scale := Vector2(hand,-1.)*224.
	var guard: Vector2 = center+(pose[0]-Vector2(0,1.25))*scale
	var tip: Vector2 = center+(pose[1]-Vector2(0,1.25))*scale
	o.panel(1492,46,380,372)
	o.text_at(Vector2(1492,85),"FINISH    /    YOUR VIEW",20,o.ICE,380)
	o.draw_line(Vector2(1518,103),Vector2(1846,103),Color("344e6b"),1.5)
	# Reference anatomy, tucked free arm and high collar.
	var shoulder := center+Vector2(40,-35)*flip
	var free := center+Vector2(-40,-35)*flip
	var forearm := center+Vector2(-78,-6)*flip
	sleeve(o,free,forearm,25,STEEL)
	sleeve(o,forearm,forearm+Vector2(-18,-41)*flip,18,STEEL)
	var jacket := PackedVector2Array()
	for v in [Vector2(-43,-43),Vector2(-17,-54),Vector2(17,-54),Vector2(43,-43),
			Vector2(36,7),Vector2(42,69),Vector2(0,84),Vector2(-42,69),Vector2(-36,7)]:
		jacket.append(center+v)
	o.draw_colored_polygon(jacket,STEEL)
	o.draw_polyline(jacket,EDGE,2,true)
	o.draw_line(center+Vector2(-37,54),center+Vector2(37,54),Color("5d7894"),3,true)
	var head := center+Vector2(0,-73)
	sleeve(o,head+Vector2(0,-6),head+Vector2(0,6),48,CLOTH)
	sleeve(o,head+Vector2(0,-6),head+Vector2(0,6),41,Color("253950"))
	for y in range(-12,15,5):
		o.draw_line(head+Vector2(-16,y),head+Vector2(16,y),Color("506780"),1.)
	var elbow := center+Vector2(52,20)*flip
	if p.number==1: elbow = center+Vector2(38,-8)*flip
	elif p.number==9: elbow = center+Vector2(76,-50)*flip
	elif guard.x*hand<center.x*hand: elbow = center+Vector2(19,19)*flip
	sleeve(o,shoulder,elbow,29,CLOTH)
	sleeve(o,elbow,guard,22,CLOTH)
	# The arc of travel is separate from the green blade at the finish.
	var arrow := Vector2(p.direction.x,-p.direction.y)
	var end := guard-24.*arrow
	var tail := end-arrow*63.
	o.draw_line(tail,end,EDGE,10,true)
	o.draw_line(tail,end,Color("ffcf80"),5,true)
	for side in [-1,1]:
		o.draw_line(end,end-13.*arrow+arrow.orthogonal()*side*10.,Color("ffcf80"),5,true)
	o.draw_line(guard,tip,EDGE,10,true)
	o.draw_line(guard,tip,TIP,5,true)
	o.draw_circle(guard,17.,EDGE,true,-1,true)
	o.draw_circle(guard,14.,CLOTH,true,-1,true)
	o.draw_circle(guard,9.,Color("496780"),true,-1,true)
	o.draw_circle(tip,8.,EDGE,true,-1,true)
	o.draw_circle(tip,5.5,TIP,true,-1,true)
	var palm := "Palm down" if p.pronate else "Palm up"
	o.text_at(Vector2(1492,389),p.TARGETS[p.number-1]+"   ·   "+palm,23,Color.WHITE,380)
