extends Control
## Line icons share a 24-unit design grid.
var symbol := ""

func line(p: Array) -> void:
	draw_polyline(PackedVector2Array(p),Color.WHITE,1.75,true)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0.,size/24.)
	match symbol:
		"mask":
			line([Vector2(12,2),Vector2(7,3),Vector2(5,6),Vector2(5,13),Vector2(8,17),Vector2(12,18),Vector2(16,17),Vector2(19,13),Vector2(19,6),Vector2(17,3),Vector2(12,2)])
			line([Vector2(5,12),Vector2(3,18),Vector2(12,22),Vector2(21,18),Vector2(19,12)])
			for x in [9,12,15]: line([Vector2(x,6),Vector2(x,13)])
		"guard":
			draw_arc(Vector2(12,14),9,PI,TAU,32,Color.WHITE,1.8,true)
			line([Vector2(2,14),Vector2(22,14)])
			line([Vector2(12,1),Vector2(12,5)])
			line([Vector2(12,14),Vector2(12,22)])
			line([Vector2(12,18),Vector2(16,19)])
		"shoe":
			line([Vector2(2,18),Vector2(2,8),Vector2(6,10),Vector2(10,6),Vector2(16,12),Vector2(21,13),Vector2(22,17),Vector2(18,19),Vector2(2,18)])
			line([Vector2(2,15),Vector2(21,16)])
			for x in [11,14]: line([Vector2(x,x-3),Vector2(x-2,x-1)])
		"sock":
			line([Vector2(5,2),Vector2(15,2),Vector2(15,12),Vector2(20,15),Vector2(21,18),Vector2(19,21),Vector2(15,22),Vector2(6,17),Vector2(5,15),Vector2(5,2)])
			line([Vector2(5,6),Vector2(15,6)])
			line([Vector2(5,12),Vector2(9,13),Vector2(10,16),Vector2(9,19)])
		"glove":
			line([Vector2(7,21),Vector2(6,16),Vector2(3,10),Vector2(5,9),Vector2(8,12),Vector2(7,4),Vector2(10,3),Vector2(11,10),Vector2(11,2),Vector2(14,2),Vector2(15,10),Vector2(16,4),Vector2(19,5),Vector2(19,14),Vector2(17,17),Vector2(17,21),Vector2(7,21)])
			line([Vector2(7,17),Vector2(17,17)])
		"jacket":
			line([Vector2(7,21),Vector2(7,10),Vector2(5,17),Vector2(1,16),Vector2(4,5),Vector2(9,3),Vector2(12,6),Vector2(15,3),Vector2(20,5),Vector2(23,16),Vector2(19,17),Vector2(17,10),Vector2(17,21),Vector2(7,21)])
			line([Vector2(12,6),Vector2(14,10),Vector2(14,21)])
		"lock":
			draw_arc(Vector2(12,10),5,PI,TAU,24,Color.WHITE,2.,true)
			draw_rect(Rect2(5,10,14,11),Color.WHITE,false,2.,true)
			draw_circle(Vector2(12,15),1.5,Color.WHITE)
		"check": line([Vector2(4,12),Vector2(10,18),Vector2(20,6)])
		"left": line([Vector2(15,5),Vector2(8,12),Vector2(15,19)])
		"right": line([Vector2(9,5),Vector2(16,12),Vector2(9,19)])
		"rotate":
			draw_arc(Vector2(12,12),8,0.,1.69*PI,36,Color.WHITE,1.8,true)
			line([Vector2(14,1),Vector2(17,6),Vector2(11,7)])
		"zoom":
			draw_arc(Vector2(10,10),7,0.,TAU,32,Color.WHITE,1.8,true)
			line([Vector2(15,15),Vector2(22,22)])
			line([Vector2(6,10),Vector2(14,10)])
			line([Vector2(10,6),Vector2(10,14)])
		"medal":
			draw_arc(Vector2(12,14),7,0.,TAU,28,Color.WHITE,1.8,true)
			line([Vector2(8,8),Vector2(4,2),Vector2(10,2),Vector2(13,7)])
			line([Vector2(14,4),Vector2(15,2),Vector2(20,2),Vector2(16,8)])
			draw_colored_polygon(PackedVector2Array([Vector2(12,10),Vector2(15,14),Vector2(12,18),Vector2(9,14)]),Color.WHITE)
		"search":
			draw_arc(Vector2(10,10),7,0.,TAU,32,Color.WHITE,1.8,true)
			line([Vector2(15,15),Vector2(22,22)])
