extends Node3D
const G = preload("res://rendering/geometry.gd")
var human := preload("res://input/human.gd").new()
var w := preload("res://simulation/weapons/epee.gd").new()
var view := preload("res://rendering/weapon_view.gd").new()
var target := preload("res://practice/target.gd").new()
var tick := 0
var hud := Label.new()
var shoulder := Vector3(0.18,1.405,0)
var sleeve := G.rod(self,0.07,0.044,G.material("eeeef2"))
func _ready() -> void:
	add_child(view)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0,1.63,0.08)
	cam.rotation.x = -0.23
	cam.near = 0.025
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation.x = -0.8
	for i in 5:
		var disc := G.rod(self,0.175-i*0.033,0.175-i*0.033,G.material("e34931" if i%2==0 else "f2f3fa"))
		G.align_part(disc,target.center-Vector3.BACK*0.02,target.center+Vector3.BACK*i*0.0003)
	add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _input(e: InputEvent) -> void:
	human.event(e)
	if e.is_action_pressed("ui_cancel"): get_tree().quit()
func _physics_process(dt: float) -> void:
	tick += 1
	w.step(human.sample(tick,w.extension),shoulder,0,dt)
	target.step(w,dt)
func _process(_dt: float) -> void:
	if not tick: return
	var elbow := shoulder+Vector3(0.12,-0.28,-0.1)
	G.align_part(sleeve,elbow,w.palm)
	view.update(w,elbow)
	hud.text = "   Hits %d    Flex %.1f mm    Switch %.2f mm" % [target.hits,w.beam.bend.length()*1000,w.button.travel*1000]
