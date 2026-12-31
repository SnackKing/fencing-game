extends RefCounted
const Registry = preload("res://rules/penalties.gd")
const WINDOW := 45000
var cards := Registry.new()
var sanctions := []
var goal := 15
var score := [0,0]
var lights := [false,false]
var first := -1
var remaining := 180000000
var idle := 0
var period := 1
var winner := -1
var priority := -1
var top_seed := 0
var passive := 0
var reason := ""
var rng := RandomNumberGenerator.new()

func _init(seed_value := 1) -> void:
	rng.seed = seed_value
	top_seed = rng.randi_range(0,1)

func signal_hit(side: int,stamp: int) -> void:
	if winner>=0 or stamp<0: return
	if first<0: first = stamp
	if stamp-first<=WINDOW: lights[side] = true

func annul(side: int) -> void:
	lights[side] = false
	idle = 0

func award(left: bool,right: bool) -> void:
	if winner>=0: return
	idle = 0
	if left and right and (score==[goal-1,goal-1] or priority>=0): return
	if left: score[0] += 1
	if right: score[1] += 1
	if maxi(score[0],score[1])>=goal or (priority>=0 and score[0]!=score[1]):
		winner = 0 if score[0]>score[1] else 1

func decide() -> void:
	reason = "Double touche" if lights[0] and lights[1] else ("Touche" if lights[0] or lights[1] else "Annulée")
	award(lights[0],lights[1])
	first = -1

func sanction(side: int,row: String) -> void:
	reason = cards.card(side,row)
	if reason: sanctions.append([period,remaining,side,row,reason])
	if row in Registry.ANNUL: annul(side)
	if reason=="Red": award(side==1,side==0)
	if reason in ["Black","Elimination"]: winner = 1-side

func advance(us: int) -> String:
	remaining = maxi(0,remaining-us)
	idle += us
	if remaining==0:
		if period<3: return "Break"
		if score[0]!=score[1]:
			winner = 0 if score[0]>score[1] else 1
		elif priority>=0: winner = priority
		else:
			priority = rng.randi_range(0,1)
			remaining = 60000000
			idle = 0
			return "Priorité"
		return "Temps"
	if idle>=60000000 and score!=[goal-1,goal-1] and priority<0:
		idle = 0
		passive += 1
		sanctions.append([period,remaining,-1,"0.5","P-red" if passive==1 else "P-black"])
		if passive==1:
			award(true,true)
			return "P-red"
		winner = top_seed if score[0]==score[1] else (0 if score[0]>score[1] else 1)
		return "P-black"
	return ""

func next_period() -> void:
	period += 1
	remaining = 180000000
	idle = 0
