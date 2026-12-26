extends Resource

@export var blade_length := 0.90 # m from the front of the guard through the button
@export var blade_mass := 0.174
@export var tip_mass := 0.009
# BF D estimate. This taper gives 50 mm of vertical flex in the m.15 fixture.
@export var rigidity := 15.9 # N m² at forte
@export var anisotropy := 1.38
# Estimated lateral and vertical modal damping ratios in the blade frame.
@export var damping := Vector2(0.15,0.085)
# Estimated settling time per stage for local bending (s).
@export var local_flex_time := .020
@export var friction := 0.22
@export var recoil_rate := 28. # 1/s, estimated recovery of hand displacement
# Estimated wrist response time (s) and angular velocity gain (N m s/rad).
@export var wrist_response := 0.018
@export var wrist_drive := 1.4
@export var segments := 24
@export var shoulder_height := 1.405
@export var upper_arm := 0.323
@export var forearm := 0.369
@export var thigh := 0.478
@export var shin := 0.465
@export var stance := 0.56
@export var switch_travel := 0.0012
@export var total_travel := 0.0016
@export var tip_preload := 5.8
@export var spring_rate := 1550.0
@export var tissue_rate := 1500.0
# Estimated travel after the button bottoms out, in metres of lost reach.
@export var max_shortening := 0.18
@export var tip_radius := 0.004
