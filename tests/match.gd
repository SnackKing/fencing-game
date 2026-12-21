extends SceneTree
const World = preload("res://simulation/world.gd")
const AI = preload("res://ai/opponent.gd")
const Director = preload("res://referee/director.gd")
const Command = preload("res://controllers/command.gd")
func _initialize() -> void:
	var w := World.new(-1,1,false,-1,true)
	var ref := Director.new(32)
	var a := AI.new(4,423,false)
	var b := AI.new(3,637,true)
	var c := Command.new()
	var last := -1
	for i in 180000:
		var r := ref.rules
		if ref.phase=="Fence":
			ref.step(w,a.sample(i,w.a,w.b,r.score[0]-r.score[1],r.remaining/1e6),b.sample(i,w.b,w.a,r.score[1]-r.score[0],r.remaining/1e6))
		else:
			ref.skip = true
			ref.step(w,c,c)
		if ref.sequence!=last and ref.phase=="Halt":
			a.begin_exchange()
			b.begin_exchange()
			print(i," ",ref.reason," ",r.score)
		last = ref.sequence
		if ref.phase=="Finished":
			print("Finished ",r.winner," at ",i)
			quit(0 if maxi(r.score[0],r.score[1])==15 else 1)
			return
	print("Timeout ",ref.phase," ",w.a.center," ",w.b.center)
	quit(1)
