extends RefCounted
## Tissue and spring in series. Interpolate both edges of the closed interval.
var cfg = preload("res://simulation/default.tres")
var travel := 0.0
var force := 0.0
var held := 0.0
var latched := false
var last_depth := 0.0
var grounded := false

func sample(depth: float, axial: float, earth: bool, dt: float) -> float:
	grounded = earth
	var d := depth*maxf(0,axial)
	var threshold: float = cfg.switch_travel+(cfg.tip_preload+cfg.spring_rate*cfg.switch_travel)/cfg.tissue_rate
	travel = clampf((cfg.tissue_rate*d-cfg.tip_preload)/(cfg.spring_rate+cfg.tissue_rate),0,cfg.total_travel)
	force = clampf((d-travel)*cfg.tissue_rate,0,45)
	var start := 0.0
	var end := dt
	if last_depth < threshold and d >= threshold:
		start = dt*(threshold-last_depth)/(d-last_depth)
	elif last_depth >= threshold and d < threshold:
		end = dt*(last_depth-threshold)/(last_depth-d)
	elif d < threshold:
		end = 0
	var hit := -1.0
	if not earth and not latched and end-start+held >= 0.002:
		hit = start+0.002-held
		latched = true
	held = 0.0 if earth or d < threshold else held+end-start
	if depth < -0.005:
		latched = false
	last_depth = 0.0 if earth else d
	return hit
