extends RefCounted
## Packed chunks are written outside physics. Retain recent input in memory.
var history := []
var chunks := []
var recording := true
var destination := "user://last_bout.epee"
func snapshot(world,ref) -> Dictionary:
	var data := {"tick":world.tick,"bodies":[]}
	for body in [world.a,world.b]:
		data.bodies.append({"front":body.front,"rear":body.rear,"center":body.center,"phase":body.phase,"joints":body.joints,"fatigue":body.load_state.value,"points":body.w.points,"angle":body.w.angle,"angular_velocity":body.w.omega,"flex":body.w.beam.bend,"flex_rate":body.w.beam.velocity,"extension":body.w.extension})
	if ref:
		data.rules = [ref.phase,ref.rules.score.duplicate(),ref.rules.remaining,ref.rules.period,ref.rules.priority,ref.rules.winner]
	return data
func append(world,ref,c,d) -> void:
	if not recording: return
	history.append([world.tick,c.state(),d.state()])
	if world.tick%240==0:
		chunks.append(var_to_bytes([history,snapshot(world,ref)]))
		history = []
func finish(world,ref) -> void:
	if not recording: return
	var f := FileAccess.open(destination,FileAccess.WRITE)
	if not f: return
	f.store_var(["EPEE",1,240])
	for chunk in chunks: f.store_var(chunk)
	f.store_var(var_to_bytes([history,snapshot(world,ref)]))
	f.close()
	recording = false
