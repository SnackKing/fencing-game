extends RefCounted
## Device-local Elo. A public rating of zero means placements are incomplete.
const START := 1000
const MAX_RATING := 3000
const K := 40
const PLACEMENT_K := 80
const PLACEMENTS := 5
const TIERS := ["U","E","D","C","B","A"]
const DIVISIONS := ["V","IV","III","II","I"]
const STEP := 40
const BASE := 700
const HISTORY := 5

var file := ""
var rating := 0
var peak := 0
var wins := 0
var losses := 0
var scored := 0
var conceded := 0
var recent := []
var unsaved := false

func placements() -> int:
	return mini(PLACEMENTS,wins+losses)

func public_rating() -> int:
	return rating if placements()==PLACEMENTS else 0

static func division(points: int) -> int:
	if points<=0: return -1
	return clampi(floori(float(points-BASE)/STEP),0,TIERS.size()*DIVISIONS.size()-1)

static func tier(points: int) -> int:
	return floori(float(division(points))/DIVISIONS.size())

# The first and last divisions include all ratings beyond the regular bands.
static func floor_for(index: int) -> int:
	return BASE+index*STEP if index>0 else 1

static func title(points: int) -> String:
	if points<=0: return "Unrated"
	return "%s %s"%[TIERS[tier(points)],DIVISIONS[division(points)%DIVISIONS.size()]]

static func label(points: int) -> String:
	return "%s   %d"%[title(points),points] if points else "Unrated"

static func progress(points: int,completed: int) -> String:
	if completed<PLACEMENTS: return "Placements   %d/%d"%[completed,PLACEMENTS]
	return label(points)

static func effective(points: int) -> int:
	return points if points else START

# Each fencer's own placement count determines their adjustment. An established
# player keeps the normal K even when their opponent is still placing.
static func delta(ours: int,faced: int,won: bool,completed: int) -> int:
	var me := effective(ours)
	var opponent := effective(faced)
	var expected := 1./(1.+pow(10.,(opponent-me)/400.))
	var weight := PLACEMENT_K if completed<PLACEMENTS else K
	var magnitude := maxi(1,roundi(weight*((1.-expected) if won else expected)))
	return mini(magnitude,MAX_RATING-me) if won else -mini(magnitude,me-1)

func record(faced: int,won: bool,ours: int,theirs: int,rival_placements := PLACEMENTS) -> int:
	var change := delta(rating,faced,won,placements())
	rating = effective(rating)+change
	if won: wins += 1
	else: losses += 1
	if wins+losses==PLACEMENTS: peak = rating
	elif wins+losses>PLACEMENTS: peak = maxi(peak,rating)
	scored += ours
	conceded += theirs
	var shown := faced if rival_placements==PLACEMENTS else 0
	recent.push_front([int(won),ours,theirs,shown,change])
	if recent.size()>HISTORY: recent.pop_back()
	unsaved = not save()
	return change

func read(path: String) -> void:
	file = path
	recent.clear()
	unsaved = false
	var cfg := ConfigFile.new()
	if cfg.load(file)!=OK: return
	for key in ["rating","peak","wins","losses","scored","conceded"]:
		var value = cfg.get_value("career",key,0)
		if value is int and value>=0:
			set(key,mini(value,MAX_RATING) if key in ["rating","peak"] else value)
	var rows = cfg.get_value("career","recent",[])
	if rows is Array:
		for row in rows.slice(0,HISTORY):
			if not (row is Array and row.size()==5 and row.all(func(n): return n is int)): continue
			if row[0] not in [0,1] or row[1]<0 or row[2]<0: continue
			if row[3]<0 or row[3]>MAX_RATING or absi(row[4])>PLACEMENT_K: continue
			recent.append(row)

func save() -> bool:
	# Tests and disposable sessions can run in memory without a player profile.
	if file.is_empty(): return true
	var cfg := ConfigFile.new()
	for key in ["rating","peak","wins","losses","scored","conceded","recent"]:
		cfg.set_value("career",key,get(key))
	if cfg.save(file+".tmp")!=OK: return false
	return DirAccess.rename_absolute(file+".tmp",file)==OK
